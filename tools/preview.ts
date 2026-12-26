import { resolve } from "node:path";
import { strict as assert } from "node:assert";

const mj = resolve(process.env.MJ_ROOT ?? "../monkeyjump");
const { Session } = await import(mj + "/src/session.ts");
const { makeMoment } = await import(mj + "/src/toybox/system.ts");
const { MFloat } = await import(mj + "/src/vm/values.ts");
const { resolvePath } = await import(mj + "/src/sim/debug.ts");
const prg = process.argv[2] ?? "bin/release/Heliopolis.prg";

type Case = { battery: number; hour: number; charging?: boolean; inbox?: boolean; timer?: number; text?: string; clock12?: boolean };

function preview(name: string, { battery, hour, charging = false, inbox = false, timer = 0, text, clock12 = false }: Case) {
    const session = new Session(prg);
    const { sim } = session;
    const { vm } = sim;
    sim.epochS = Date.UTC(2026, 11, 15, hour, 9, 38) / 1000;
    const system = vm.nativeModule("Toybox.System");
    const stats = system.members.get(vm.idOf("getSystemStats")).native;
    vm.defNative(system, "getSystemStats", (...args: unknown[]) => {
        const result = stats(...args);
        vm.setMember(result, vm.idOf("battery"), new MFloat(battery));
        vm.setMember(result, vm.idOf("charging"), charging);
        return result;
    });
    const settings = system.members.get(vm.idOf("getDeviceSettings")).native;
    vm.defNative(system, "getDeviceSettings", (...args: unknown[]) => {
        const result = settings(...args);
        vm.setMember(result, vm.idOf("is24Hour"), !clock12);
        return result;
    });

    const api = vm.nativeModule("Toybox.Complications");
    const idClass = vm.nativeClass("Toybox.Complications.Id");
    const iterator = vm.nativeClass("Toybox.Complications.Iterator");
    const entry = vm.nativeClass("Toybox.Complications.Complication");
    const labels = name === "standalone" ? [] : ["Companion Inbox", "Companion Deadline", "Companion Duration", "Companion Preview"];
    const values = new Map<number, number | string>([[13, 7 * 3600], [14, 17 * 3600], [100, Number(inbox)], [101, sim.epochS + timer], [102, timer ? 600 : 0]]);
    if (text !== undefined) { values.set(103, text); }
    if (name === "fallback") {
        values.delete(13);
        values.delete(14);
    }
    vm.defConst(api, "COMPLICATION_TYPE_SUNRISE", 13);
    vm.defConst(api, "COMPLICATION_TYPE_SUNSET", 14);
    vm.defNative(idClass, "initialize", (_vm, obj, args) => {
        obj.nat = args[0];
        return null;
    });
    function item(key: number) {
        const result = vm.newObject(entry);
        const id = vm.newObject(idClass);
        id.nat = key;
        vm.setMember(result, vm.idOf("longLabel"), labels[key - 100] ?? null);
        vm.setMember(result, vm.idOf("complicationId"), id);
        vm.setMember(result, vm.idOf("value"), values.get(key) ?? null);
        return result;
    }
    vm.defNative(api, "getComplications", () => {
        const list = vm.newObject(iterator);
        list.nat = 0;
        return list;
    });
    vm.defNative(iterator, "next", (_vm, list) => list.nat < labels.length ? item(100 + list.nat++) : null);
    vm.defNative(api, "getComplication", (_vm, _self, args) => item(args[0].nat));
    const profile = vm.nativeModule("Toybox.UserProfile");
    const getProfile = profile.members.get(vm.idOf("getProfile")).native;
    let bedtime: number | null = null;
    let wake: number | null = null;
    vm.defNative(profile, "getProfile", (...args: unknown[]) => {
        const result = getProfile(...args);
        vm.setMember(result, vm.idOf("upcomingSleepTime"), bedtime === null ? null : makeMoment(vm, bedtime));
        vm.setMember(result, vm.idOf("upcomingWakeTime"), wake === null ? null : makeMoment(vm, wake));
        return result;
    });
    const opened: number[] = [];
    vm.defNative(api, "exitTo", (_vm, _self, args) => {
        opened.push(args[0].nat);
        return null;
    });
    session.start();
    session.run("wait 300ms");
    assert.equal(sim.crash, null, JSON.stringify(sim.crash));
    const check = (variable: string, expected: number | boolean) => {
        session.run("expect view.mStatus." + variable + " == " + expected);
    };
    sim.invoke(sim.views.at(-1).delegate, "onPress", [null]);
    assert.deepEqual(opened, labels.length ? [100] : [], "Holding the face opens the companion app, when there is one");
    check("night", name === "fallback" ? false : hour < 7 || hour >= 17);
    check("reply", inbox);
    check("remainingSeconds", timer);
    check("durationSeconds", timer ? 600 : 0);
    assert.equal(previewText(session), inbox && text ? text : null);
    assert.ok(sim.memoryUsed() < 128 * 1024);
    console.log(name, sim.memoryUsed(), "bytes");
    session.shot("out/" + name + ".png");
    if (name === "day") {
        session.run("call view.onEnterSleep; wait 300ms; expect view.mSleep == true");
        session.shot("out/sleep.png");
        if (process.argv.includes("--sweep")) { checkSleep(session); }
        session.run("call view.onExitSleep; wait 300ms; expect view.mSleep == false");
    }
    if (text && !timer) {
        values.set(100, 0);
        session.run("suspend 3s; wait 200ms");
        assert.equal(previewText(session), null, "A read push keeps its preview hidden");
        values.set(100, 1);
        values.set(103, "");
        session.run("suspend 3s; wait 200ms");
        assert.equal(previewText(session), null, "A cleared preview stays hidden");
        session.shot("out/" + name + "-read.png");
    }
    if (timer) {
        values.set(100, 0);
        session.run("suspend 3s; wait 200ms");
        check("reply", false);
        check("remainingSeconds", timer - 3);
        session.run("suspend 325s; wait 200ms");
        check("remainingSeconds", 0);
    }
    if (name === "day" || name === "morning") {
        const at = (day: number, hour: number, minute = 0) => Date.UTC(2026, 11, day, hour, minute) / 1000;
        function checkDial(time: number, filament: boolean, label: string) {
            sim.epochS = time - Math.floor(sim.nowMs() / 1000);
            session.run("call view.onEnterSleep; wait 200ms");
            const reference = sim.screenshot().px.slice();
            session.run("call view.onExitSleep; wait 300ms");
            assert.equal(sim.crash, null, JSON.stringify(sim.crash));
            const actual = sim.screenshot().px;
            assert.equal(reference.every((pixel: number, i: number) => pixel === actual[i]), filament, label);
        }
        bedtime = at(15, 22, 30);
        wake = at(16, 7);
        checkDial(at(15, 22, 29), false, "before bedtime");
        bedtime = at(16, 23);
        checkDial(at(15, 22, 30), true, "filament on wrist raise at bedtime");
        checkDial(at(16, 0), true, "midnight");
        session.shot("out/scheduled-" + name + ".png");
        checkDial(at(16, 6, 59), true, "before wake");
        wake = at(17, 8);
        checkDial(at(16, 7), false, "scheduled wake");
        wake = null;
        checkDial(at(16, 8), false, "missing wake time");
        bedtime = null;
    }
}
function previewText(session: InstanceType<typeof Session>): string | null {
    const value = resolvePath(session.sim, "view.mStatus.preview");
    return value === null ? null : String(value);
}

preview("day", { battery: 87, hour: 10 });
preview("night", { battery: 53, hour: 22, inbox: true, timer: 324, text: "Timer set" });
preview("low", { battery: 7, hour: 22 });
preview("charging", { battery: 68, hour: 10, charging: true });
preview("standalone", { battery: 100, hour: 17 });
preview("fallback", { battery: 80, hour: 17 });
preview("message", { battery: 76, hour: 14, inbox: true, clock12: true, text: "Table for two at Sora is ready, take the lift to the 4th floor" });
preview("morning", { battery: 91, hour: 9, inbox: true, clock12: true, text: "Rain from 11, take a coat" });

function checkSleep(session: InstanceType<typeof Session>) {
    const { sim } = session;
    const { vm } = sim;
    const system = vm.nativeModule("Toybox.System");
    const settings = system.members.get(vm.idOf("getDeviceSettings")).native;
    let use24 = true;
    vm.defNative(system, "getDeviceSettings", (...args: unknown[]) => {
        const result = settings(...args);
        vm.setMember(result, vm.idOf("is24Hour"), use24);
        return result;
    });

    const { w, h } = sim.screen;
    const runs = new Uint16Array(w * h);
    const area = Math.PI * (w / 2) ** 2;
    const originalEpoch = sim.epochS;
    const midnightPixels: Uint32Array[] = [];
    const firstLitRow24: number[] = [];
    for (const format of [24, 12]) {
        use24 = format === 24;
        runs.fill(0);
        let max = 0, longest = 0, peak = "";
        const midnight = Date.UTC(2026, 11, 15) / 1000;
        const saved = new Set([0, 65, 154, 208, 427, 538, 569, 608, 719, 720, 1088, 1208, 1439]);
        let noonPixels = new Uint32Array();
        for (let minute = 0; minute < 1444; minute++) {
            sim.epochS = midnight + minute * 60 - Math.floor(sim.nowMs() / 1000);
            sim.requestUpdate("requestUpdate");
            sim.runFor(100);
            assert.equal(sim.crash, null, JSON.stringify(sim.crash));
            const image = sim.screenshot();
            let count = 0, firstLitRow = h;
            for (let i = 0; i < image.px.length; i++) {
                if ((image.px[i] & 0xffffff) === 0) { runs[i] = 0; continue; }
                count++;
                firstLitRow = Math.min(firstLitRow, Math.floor(i / w));
                longest = Math.max(longest, ++runs[i]);
            }
            const label = String(Math.floor(minute / 60)).padStart(2, "0") + String(minute % 60).padStart(2, "0");
            assert.ok(count > 0, "Blank frame " + label);
            if (use24) {
                firstLitRow24.push(firstLitRow);
            } else {
                assert.ok(firstLitRow < firstLitRow24[minute]! - 8, "No AM or PM above the digits at " + label);
            }
            if (minute === 0) { midnightPixels.push(image.px.slice()); }
            if (minute === 720) { noonPixels = image.px.slice(); }
            if (count > max) { max = count; peak = label; }
            if (saved.has(minute)) { session.shot("out/sleep-" + format + "-" + label + ".png"); }
        }
        console.log(format + "h", "peak", peak, max, (100 * max / area).toFixed(2) + "%", "longest lit run", longest);
        if (format === 12) {
            assert.notDeepEqual(midnightPixels[1], noonPixels, "12 AM and 12 PM should differ");
            assert.notDeepEqual(midnightPixels[0], midnightPixels[1], "Midnight should change with the clock format");
        }
        assert.ok(longest <= 4, "A pixel stayed lit longer than four minutes");
        assert.ok(max < area * 0.1);
    }
    sim.epochS = originalEpoch;
}
