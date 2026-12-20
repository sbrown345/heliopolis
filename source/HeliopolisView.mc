import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.WatchUi;

const IVORY = 0xF4EAD5;
const GOLD_HI = 0xF7DD95;
const GOLD = 0xD4A951;
const GOLD_MID = 0x9C7630;
const GOLD_DEEP = 0x5A4015;
const GOLD_DARK = 0x281C08;
const TURQ = 0x52F2E2;
const TURQ_CORE = 0xD6FFFA;
const TURQ_GLOW = 0x167F78;
const TURQ_DIM = 0x0D302D;
const EMBER = 0xFF5022;
const EMBER_DEEP = 0x801808;
const STAR = 0xDCE6FF;
const STAR_DIM = 0x7D88A6;

const DESIGN_RADIUS = 233.0;
const SPIRAL_TURNS = 3.5;
const SPIRAL_STEPS = 98;
const NUMERALS = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"];

const NIXIE_HEIGHT = 150;
const NIXIE_GAP = 16;
const NIXIE_COLON = 40;
const NIXIE = [
    [76, 1, 38, 38, 38, 0, 180, 1, 38, 112, 38, 180, 0, 0, 0, 38, 0, 112, 0, 76, 38, 76, 112],
    [44, 0, 28, 0, 28, 150, 0, 28, 0, 8, 22],
    [76, 1, 38, 38, 38, 320, 165, 0, 67.1, 62.4, 0, 150, 0, 0, 150, 76, 150],
    [76, 0, 4, 0, 74, 0, 0, 74, 0, 38, 74, 1, 38, 112, 38, 215, 90],
    [76, 0, 56, 0, 56, 150, 0, 56, 0, 0, 104, 0, 0, 104, 76, 104],
    [76, 0, 72, 0, 8, 0, 0, 8, 0, 7.4, 84.3, 1, 38, 110, 40, 215, 140],
    [76, 0, 62, 0, 5.1, 93, 2, 38, 112, 38],
    [76, 0, 2, 0, 76, 0, 0, 76, 0, 24, 150],
    [76, 2, 38, 37, 34, 2, 38, 110, 39],
    [76, 0, 14, 150, 70.9, 57, 2, 38, 38, 38]
];
const NIXIE_COLORS = [0x3A1404, 0x9C4318, 0xFFB54A];
const NIXIE_PENS = [9.0, 5.6, 2.4];
// AMOLED burn-in: the time moves every minute through 44 positions.
const NIXIE_SHIFT_X = [-10, 4, -4, 10];
const NIXIE_SHIFT_Y = [-15, 3, -9, 9, -3, 15, -12, 6, -6, 12, 0];

class HeliopolisView extends WatchUi.WatchFace {
    var mStatus as CityStatus = new CityStatus();
    var mBattery as Float = 0.0;
    var mCharging as Boolean = false;
    var mSleep as Boolean = false;
    var mScheduleMinute as Number = -1;
    var mScheduledSleep as Boolean = false;
    var mW as Number = 0;
    var mH as Number = 0;
    var mCx as Number = 0;
    var mCy as Number = 0;
    var mR as Float = 0.0;
    var mS as Float = 1.0;
    var mDial as Graphics.BufferedBitmapReference? = null;
    var mDialKey as Number = -1;
    var mDateFont as Graphics.FontType = Graphics.FONT_SMALL;
    var mSmallFont as Graphics.FontType = Graphics.FONT_XTINY;
    var mHandShapes as Array<Array<Float> > = [];
    var mHandPts as Array<Array<Graphics.Point2D> > = [];
    var mPreviewSource as String? = null;
    var mPreviewFit as String = "";

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        mW = dc.getWidth();
        mH = dc.getHeight();
        mCx = mW / 2;
        mCy = mH / 2;
        mR = (mCx < mCy ? mCx : mCy).toFloat();
        mS = mR / DESIGN_RADIUS;
        mDateFont = vectorFont(0.105, Graphics.FONT_SMALL);
        mSmallFont = vectorFont(0.082, Graphics.FONT_XTINY);

        var hour = [-0.08, 0.020, 0.0, 0.032, 0.20, 0.056, 0.34, 0.046, 0.44, 0.022, 0.52, 0.0,
                    0.44, -0.022, 0.34, -0.046, 0.20, -0.056, 0.0, -0.032, -0.08, -0.020] as Array<Float>;
        var minute = [-0.12, 0.016, 0.0, 0.026, 0.30, 0.042, 0.56, 0.032, 0.76, 0.014, 0.86, 0.0,
                      0.76, -0.014, 0.56, -0.032, 0.30, -0.042, 0.0, -0.026, -0.12, -0.016] as Array<Float>;
        var second = [-0.24, 0.011, 0.93, 0.0035, 0.93, -0.0035, -0.24, -0.011] as Array<Float>;
        mHandShapes = [];
        mHandPts = [];
        addHand(hour);
        addHand(halo(minute, 0.012));
        addHand(minute);
        addHand([0.06, 0.005, 0.74, 0.0025, 0.74, -0.0025, 0.06, -0.005] as Array<Float>);
        addHand(halo(second, 0.009));
        addHand(second);
        ringBuffer();
        mDialKey = -1;
    }

    function vectorFont(size as Float, fallback as Graphics.FontType) as Graphics.FontType {
        var f = Graphics.getVectorFont({:face => ["RobotoCondensedBold"], :size => (mR * size).toNumber()});
        return f != null ? f : fallback;
    }

    function halo(shape as Array<Float>, k as Float) as Array<Float> {
        var lo = shape[0];
        var hi = shape[0];
        for (var i = 0; i < shape.size(); i += 2) {
            if (shape[i] < lo) { lo = shape[i]; }
            if (shape[i] > hi) { hi = shape[i]; }
        }
        var out = new [shape.size()] as Array<Float>;
        for (var i = 0; i < shape.size(); i += 2) {
            var along = shape[i];
            var across = shape[i + 1];
            out[i] = along == hi ? along + k : (along == lo ? along - k : along);
            out[i + 1] = across > 0.0 ? across + k : (across < 0.0 ? across - k : across);
        }
        return out;
    }

    function addHand(shape as Array<Float>) as Void {
        var scaled = new [shape.size()] as Array<Float>;
        for (var i = 0; i < shape.size(); i++) {
            scaled[i] = shape[i] * mR;
        }
        mHandShapes.add(scaled);
        var pts = new [shape.size() / 2] as Array<Graphics.Point2D>;
        for (var i = 0; i < pts.size(); i++) {
            pts[i] = [0.0, 0.0];
        }
        mHandPts.add(pts);
    }

    function onEnterSleep() as Void {
        mSleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        mSleep = false;
        mScheduleMinute = -1;
        WatchUi.requestUpdate();
    }

    function inSleepSchedule(minute as Number) as Boolean {
        if (minute != mScheduleMinute) {
            mScheduleMinute = minute;
            mScheduledSleep = false;
            var profile = UserProfile.getProfile();
            if (profile has :upcomingSleepTime && profile has :upcomingWakeTime) {
                var bedtime = profile.upcomingSleepTime;
                var wake = profile.upcomingWakeTime;
                mScheduledSleep = bedtime != null && wake != null && wake.value() < bedtime.value();
            }
        }
        return mScheduledSleep;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var clock = System.getClockTime();

        dc.setAntiAlias(true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (mSleep || inSleepSchedule(clock.hour * 60 + clock.min)) {
            drawSleep(dc, clock.hour, clock.min);
            return;
        }

        var stats = System.getSystemStats();
        mBattery = stats.battery;
        mCharging = stats.charging;
        mStatus.update();
        var level = (mBattery + 0.5).toNumber();
        if (level > 100) { level = 100; }
        if (level < 0) { level = 0; }
        var dial = ringBuffer();
        if (dial != null) {
            var key = level * 2 + (mStatus.night ? 1 : 0);
            if (mDialKey == -2) {
                // Baking the ring and the city in one callback comes close to the watchdog, so a purged ring delays the city one update.
                mDialKey = -1;
            } else if (key != mDialKey) {
                bakeCity(dial.getDc(), level, mStatus.night);
                mDialKey = key;
            }
            dc.drawBitmap(0, 0, dial);
        }

        if (mCharging) { drawClimbingLights(dc, level, clock.sec); }
        if (level < 10) { drawEmber(dc, clock.sec); }
        if (mStatus.reply) { drawLightning(dc, clock.sec); }
        if (mStatus.timerActive()) { drawTimer(dc); }

        var now = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        drawDate(dc, (now.day_of_week as String).toUpper(), (now.day as Number).toString(), meridiem(clock.hour));
        drawBattery(dc, level);
        drawHands(dc, ((clock.hour % 12) * 60 + clock.min) * Math.PI / 360.0,
                  (clock.min * 60 + clock.sec) * Math.PI / 1800.0, clock.sec * Math.PI / 30.0);
        var preview = mStatus.preview;
        if (!mStatus.timerActive() && preview != null) { drawPreview(dc, preview); }
    }

    function ringBuffer() as Graphics.BufferedBitmap? {
        var ref = mDial;
        var bmp = ref != null ? ref.get() as Graphics.BufferedBitmap? : null;
        if (bmp == null) {
            ref = Graphics.createBufferedBitmap({:width => mW, :height => mH, :colorDepth => 16});
            mDial = ref;
            bmp = ref.get() as Graphics.BufferedBitmap?;
            mDialKey = -2;
            if (bmp != null) {
                var bdc = bmp.getDc();
                bdc.setAntiAlias(true);
                bdc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
                bdc.clear();
                drawRing(bdc);
            }
        }
        return bmp;
    }

    function bakeCity(dc as Graphics.Dc, level as Number, night as Boolean) as Void {
        dc.setAntiAlias(true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx, mCy, 174 * mS);
        if (night) { drawStars(dc); }
        drawCity(dc, level);
        if (DIAGNOSTICS) {
            System.println("bake battery=" + level + " night=" + night);
        }
    }

    function px(dx as Numeric) as Decimal {
        return mCx + dx * mS;
    }

    function py(dy as Numeric) as Decimal {
        return mCy + dy * mS;
    }

    function fill(dc as Graphics.Dc, color as Number, flat as Array<Numeric>) as Void {
        var n = flat.size() / 2;
        var pts = new [n] as Array<Graphics.Point2D>;
        var cx = mCx;
        var cy = mCy;
        var s = mS;
        for (var i = 0; i < n; i++) {
            pts[i] = [cx + flat[2 * i] * s, cy + flat[2 * i + 1] * s];
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
    }

    function rect(dc as Graphics.Dc, color as Number, x0 as Numeric, y0 as Numeric, x1 as Numeric, y1 as Numeric) as Void {
        var l = x0 < x1 ? x0 : x1;
        var w = x0 < x1 ? x1 - x0 : x0 - x1;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(mCx + l * mS, mCy + y0 * mS, w * mS, (y1 - y0) * mS);
    }

    function dot(dc as Graphics.Dc, color as Number, x as Numeric, y as Numeric, r as Numeric) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx + x * mS, mCy + y * mS, r * mS);
    }

    function onion(c as Numeric, base as Numeric, halfW as Numeric, tip as Numeric) as Array<Numeric> {
        var profile = [0.62, 0.0, 0.92, 0.12, 1.0, 0.28, 0.9, 0.46, 0.62, 0.64, 0.32, 0.80, 0.12, 0.92];
        var h = tip - base;
        var out = [] as Array<Numeric>;
        for (var i = 0; i < profile.size(); i += 2) {
            out.add(c - profile[i] * halfW);
            out.add(base + profile[i + 1] * h);
        }
        out.add(c);
        out.add(tip);
        for (var i = profile.size() - 2; i >= 0; i -= 2) {
            out.add(c + profile[i] * halfW);
            out.add(base + profile[i + 1] * h);
        }
        return out;
    }

    function radial(dc as Graphics.Dc, color as Number, a as Float, flat as Array<Numeric>, ox as Numeric, oy as Numeric) as Void {
        var s = Math.sin(a);
        var c = Math.cos(a);
        var n = flat.size() / 2;
        var pts = new [n] as Array<Graphics.Point2D>;
        var x = mCx + ox;
        var y = mCy + oy;
        var k = mS;
        for (var i = 0; i < n; i++) {
            var along = flat[2 * i] * k;
            var across = flat[2 * i + 1] * k;
            pts[i] = [x + along * s + across * c, y - along * c + across * s];
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
    }

    function drawRing(dc as Graphics.Dc) as Void {
        dc.setPenWidth((4 * mS).toNumber());
        dc.setColor(GOLD_MID, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(mCx, mCy, mR - 2 * mS);
        dc.setPenWidth(1);
        dc.setColor(GOLD_HI, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(mCx, mCy, mR - 3 * mS);
        dc.setColor(GOLD_DEEP, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(mCx, mCy, mR - 7 * mS);

        for (var i = 0; i < 60; i++) {
            var a = i * Math.PI / 30.0;
            if (i % 5 == 0) {
                radial(dc, GOLD_HI, a, [225, 0, 218, -3.4, 211, 0], 0, 0);
                radial(dc, GOLD_MID, a, [225, 0, 211, 0, 218, 3.4], 0, 0);
            } else {
                radial(dc, GOLD_MID, a, [222, -0.6, 222, 0.6, 215, 0.6, 215, -0.6], 0, 0);
            }
        }
        for (var i = 0; i < 12; i++) {
            numeral(dc, i * Math.PI / 6.0, NUMERALS[i]);
        }
    }

    function glyph(ch as Char) as Array<Array<Numeric> > {
        if (ch == 'V') {
            return [[0.72], [0.07, 1, 0.25, 1, 0.40, 0, 0.31, 0], [0.585, 1, 0.655, 1, 0.40, 0, 0.35, 0],
                    [0, 0.935, 0.32, 0.935, 0.32, 1, 0, 1], [0.50, 0.935, 0.72, 0.935, 0.72, 1, 0.50, 1]];
        }
        if (ch == 'X') {
            return [[0.70], [0.08, 1, 0.26, 1, 0.62, 0, 0.44, 0], [0.47, 1, 0.54, 1, 0.16, 0, 0.09, 0],
                    [0, 0.935, 0.32, 0.935, 0.32, 1, 0, 1], [0.40, 0.935, 0.64, 0.935, 0.64, 1, 0.40, 1],
                    [0.02, 0, 0.24, 0, 0.24, 0.065, 0.02, 0.065], [0.36, 0, 0.70, 0, 0.70, 0.065, 0.36, 0.065]];
        }
        return [[0.34], [0.085, 0, 0.255, 0, 0.255, 1, 0.085, 1],
                [0, 0, 0.34, 0, 0.34, 0.065, 0, 0.065], [0, 0.935, 0.34, 0.935, 0.34, 1, 0, 1]];
    }

    function numeral(dc as Graphics.Dc, a as Float, text as String) as Void {
        var h = 29.0 * mS;
        var inner = 178.0 * mS;
        var gap = 0.07;
        var s = Math.sin(a);
        var c = Math.cos(a);
        var chars = text.toCharArray();
        var glyphs = [] as Array<Array<Array<Numeric> > >;
        var width = -gap;
        for (var i = 0; i < chars.size(); i++) {
            var g = glyph(chars[i]);
            glyphs.add(g);
            width += g[0][0] + gap;
        }
        var quads = [] as Array<Array<Graphics.Point2D> >;
        var u = -width / 2.0;
        for (var i = 0; i < glyphs.size(); i++) {
            var g = glyphs[i];
            for (var q = 1; q < g.size(); q++) {
                var quad = g[q];
                var pts = new [4] as Array<Graphics.Point2D>;
                for (var k = 0; k < 4; k++) {
                    var along = inner + quad[2 * k + 1] * h;
                    var across = (u + quad[2 * k]) * h;
                    pts[k] = [mCx + along * s + across * c, mCy - along * c + across * s];
                }
                quads.add(pts);
            }
            u += g[0][0] + gap;
        }
        var passes = [GOLD_DARK, 1.1, GOLD_HI, -1.8, GOLD, 0.7];
        for (var p = 0; p < passes.size(); p += 2) {
            var d = (passes[p + 1] as Float) * mS;
            dc.setColor(passes[p] as Number, Graphics.COLOR_TRANSPARENT);
            for (var q = 0; q < quads.size(); q++) {
                var pts = quads[q];
                for (var k = 0; k < 4; k++) {
                    var pt = pts[k];
                    pt[0] += d;
                    pt[1] += d;
                }
                dc.fillPolygon(pts);
            }
        }
    }

    function drawStars(dc as Graphics.Dc) as Void {
        var stars = [-6, -168, 3, 34, -163, 1, -34, -160, 1, 60, -153, 2, -50, -156, 1, -66, -124, 1, 68, -127, 2,
                     -141, -84, 2, 143, -90, 1, -157, -60, 1, 156, -64, 3, -115, -80, 1, 116, -84, 1,
                     -20, -170, 1, 46, -166, 1, -28, -132, 1, 30, -128, 2, -163, -56, 1];
        for (var i = 0; i < stars.size(); i += 3) {
            var x = stars[i];
            var y = stars[i + 1];
            var kind = stars[i + 2];
            if (kind == 3) {
                fill(dc, STAR, [x, y - 6, x + 1.2, y - 1.2, x + 6, y, x + 1.2, y + 1.2, x, y + 6, x - 1.2, y + 1.2, x - 6, y, x - 1.2, y - 1.2]);
            } else {
                dot(dc, kind == 2 ? STAR : STAR_DIM, x, y, kind == 2 ? 1.4 : 1.0);
            }
        }
    }

    function drawCity(dc as Graphics.Dc, level as Number) as Void {
        platform(dc);
        for (var m = -1; m <= 1; m += 2) {
            backDome(dc, 52 * m);
            wall(dc, m);
            spire(dc, 128 * m);
            tower(dc, 92 * m);
        }
        var coil = spiralPoints(level / 100.0);
        spiral(dc, coil, false);
        pyramid(dc);
        windows(dc, (level + 9) / 10, level < 10);
        spiral(dc, coil, true);
        rect(dc, GOLD_HI, -160, -46, 160, -44);
        if (level >= 100) {
            dot(dc, GOLD, 0, -147, 5);
            fill(dc, 0xFFF6D8, [0, -162, 2, -149, 15, -147, 2, -145, 0, -134, -2, -145, -15, -147, -2, -149]);
        }
    }

    function platform(dc as Graphics.Dc) as Void {
        fill(dc, GOLD_MID, [-158, -45, 158, -45, 150, -39, 124, -31, 90, -25, 50, -22, 0, -21,
                            -50, -22, -90, -25, -124, -31, -150, -39]);
        fill(dc, GOLD_DEEP, [-147, -37, 147, -37, 122, -30, 89, -25, 50, -22.5, 0, -21.5,
                             -50, -22.5, -89, -25, -122, -30]);
        for (var x = -150; x < 150; x += 8) {
            rect(dc, GOLD_DEEP, x + 2, -43, x + 6, -39.5);
        }
        fill(dc, GOLD, [0, -22, 4, -17, 0, -11, -4, -17]);
        dot(dc, GOLD, -158, -42, 3);
        dot(dc, GOLD, 158, -42, 3);
    }

    function dome(dc as Graphics.Dc, c as Numeric, base as Numeric, halfW as Numeric, tip as Numeric, shade as Number, body as Number, light as Number) as Void {
        var h = tip - base;
        fill(dc, shade, onion(c, base, halfW, tip));
        fill(dc, body, onion(c - halfW * 0.2, base - h * 0.02, halfW * 0.68, tip - h * 0.2));
        fill(dc, light, onion(c - halfW * 0.48, base + h * 0.14, halfW * 0.2, tip - h * 0.42));
    }

    function finial(dc as Graphics.Dc, c as Numeric, from as Numeric, to as Numeric, color as Number) as Void {
        rect(dc, color, c - 0.8, to, c + 0.8, from);
        dot(dc, color, c, (from + to) / 2.0 + 1, 1.8);
    }

    function backDome(dc as Graphics.Dc, c as Number) as Void {
        rect(dc, GOLD_DEEP, c - 8, -75, c + 8, -45);
        rect(dc, GOLD_MID, c - 10, -77, c + 10, -75);
        dome(dc, c, -77, 12, -103, GOLD_DARK, GOLD_DEEP, GOLD_MID);
        finial(dc, c, -103, -110, GOLD_MID);
    }

    function wall(dc as Graphics.Dc, m as Number) as Void {
        rect(dc, GOLD_MID, 110 * m, -67, 150 * m, -45);
        rect(dc, GOLD_DEEP, 110 * m, -56, 150 * m, -55);
        rect(dc, GOLD_HI, 110 * m, -68, 150 * m, -67);
        for (var x = 112; x < 150; x += 8) {
            rect(dc, GOLD_MID, x * m, -72, (x + 5) * m, -68);
        }
    }

    function spire(dc as Graphics.Dc, c as Number) as Void {
        rect(dc, GOLD, c - 6, -83, c + 6, -45);
        rect(dc, GOLD_HI, c - 6, -83, c - 4, -45);
        rect(dc, GOLD_DEEP, c + 3, -83, c + 6, -45);
        rect(dc, GOLD_HI, c - 9, -74, c + 9, -71);
        rect(dc, GOLD_DEEP, c - 9, -71, c + 9, -70);
        rect(dc, GOLD_HI, c - 8, -85, c + 8, -83);
        dome(dc, c, -85, 8, -101, GOLD_MID, GOLD, GOLD_HI);
        finial(dc, c, -101, -109, GOLD_HI);
    }

    function tower(dc as Graphics.Dc, c as Number) as Void {
        rect(dc, GOLD, c - 18, -87, c + 18, -45);
        rect(dc, GOLD_HI, c - 18, -87, c - 13, -45);
        rect(dc, GOLD_MID, c + 9, -87, c + 18, -45);
        rect(dc, GOLD_DEEP, c + 15, -87, c + 18, -45);
        rect(dc, GOLD_DEEP, c - 18, -81, c + 18, -80);
        rect(dc, GOLD_MID, c - 20, -51, c + 20, -45);
        rect(dc, GOLD_HI, c - 22, -91, c + 22, -87);
        rect(dc, GOLD_DEEP, c - 22, -87, c + 22, -86);
        dome(dc, c, -91, 22, -127, GOLD_MID, GOLD, GOLD_HI);
        finial(dc, c, -127, -137, GOLD_HI);
    }

    function pyramid(dc as Graphics.Dc) as Void {
        fill(dc, GOLD, [0, -147, -62, -45, 12, -45]);
        fill(dc, GOLD_DEEP, [0, -147, 12, -45, 62, -45]);
        for (var k = 0; k < 8; k++) {
            var y0 = -133 + 11 * k;
            var y1 = y0 + 11;
            var f0 = (y0 + 147) / 102.0;
            var f1 = (y1 + 147) / 102.0;
            rect(dc, GOLD_MID, -62 * f0, y0, 12 * f0, y0 + 1);
            rect(dc, GOLD_DARK, 12 * f0, y0, 62 * f0, y0 + 1);
            for (var x = -60 + (k % 2) * 5; x < 60; x += 10) {
                if (x > -62 * f0 + 2 && x < 12 * f0 - 2) {
                    rect(dc, GOLD_MID, x, y0 + 1, x + 1, y1);
                } else if (x > 12 * f1 + 2 && x < 62 * f0 - 2) {
                    rect(dc, GOLD_DARK, x, y0 + 1, x + 1, y1);
                }
            }
        }
        fill(dc, GOLD_HI, [0, -147, -62, -45, -59.5, -45, 0, -143]);
        fill(dc, GOLD_HI, [0, -147, -8.5, -133, 1.6, -133]);
        fill(dc, GOLD, [0, -147, 1.6, -133, 8.5, -133]);
    }

    function arch(dc as Graphics.Dc, color as Number, x as Numeric, bottom as Numeric, w as Numeric, h as Numeric) as Void {
        var half = w / 2.0;
        fill(dc, color, [x - half, bottom, x + half, bottom, x + half, bottom - h + w * 0.7, x, bottom - h, x - half, bottom - h + w * 0.7]);
    }

    function windows(dc as Graphics.Dc, lit as Number, ember as Boolean) as Void {
        var w = [0, -45, 14, 22, 0, -100, -53, 8, 22, 1, -84, -53, 8, 22, 1, 84, -53, 8, 22, 2, 100, -53, 8, 22, 2,
                 -116, -49, 6, 11, 3, 116, -49, 6, 11, 4, -128, -50, 4, 14, 5, 128, -50, 4, 14, 6,
                 -143, -49, 6, 11, 7, 143, -49, 6, 11, 8, -92, -99, 5, 9, 9, 92, -99, 5, 9, 9];
        for (var i = 0; i < w.size(); i += 5) {
            var x = w[i];
            var bottom = w[i + 1];
            var ww = w[i + 2];
            var hh = w[i + 3];
            var group = w[i + 4];
            if (group == 0 && ember) {
                arch(dc, EMBER_DEEP, x, bottom, ww, hh);
            } else if (group < lit) {
                arch(dc, TURQ_GLOW, x, bottom + 1.5, ww + 3, hh + 3);
                arch(dc, TURQ, x, bottom, ww, hh);
            } else {
                arch(dc, TURQ_DIM, x, bottom, ww, hh);
            }
        }
    }

    function spiralAt(t as Float) as Array<Numeric> {
        var dy = -52.0 - t * 91.0;
        var rho = 62.0 * (dy + 147.0) / 102.0 * 1.06 + 2.0;
        var th = t * SPIRAL_TURNS * 2.0 * Math.PI - Math.PI / 2.0;
        var c = Math.cos(th);
        return [rho * Math.sin(th), dy + rho * 0.15 * c, c];
    }

    function spiralPoints(tMax as Float) as Array<Array<Numeric> > {
        var out = [] as Array<Array<Numeric> >;
        if (tMax <= 0.0) { return out; }
        for (var i = 0; i <= SPIRAL_STEPS; i++) {
            var t = i.toFloat() / SPIRAL_STEPS;
            if (t > tMax) { t = tMax; }
            var p = spiralAt(t);
            p[0] = mCx + p[0] * mS;
            p[1] = mCy + p[1] * mS;
            out.add(p);
            if (t >= tMax) { break; }
        }
        return out;
    }

    function spiral(dc as Graphics.Dc, coil as Array<Array<Numeric> >, front as Boolean) as Void {
        var n = coil.size();
        if (n == 0) { return; }
        if (front) {
            spiralPass(dc, coil, true, TURQ_GLOW, 5);
            spiralPass(dc, coil, true, TURQ, 2);
        } else {
            spiralPass(dc, coil, false, TURQ_GLOW, 2);
        }
        var head = coil[n - 1];
        if ((head[2] > 0) == front) {
            dc.setColor(front ? TURQ_GLOW : TURQ_DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(head[0], head[1], 4.5 * mS);
            dc.setColor(front ? TURQ_CORE : TURQ_GLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(head[0], head[1], 2.6 * mS);
        }
    }

    function spiralPass(dc as Graphics.Dc, coil as Array<Array<Numeric> >, front as Boolean, color as Number, pen as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth((pen * mS + 0.5).toNumber());
        var prev = coil[0];
        for (var i = 1; i < coil.size(); i++) {
            var p = coil[i];
            if ((prev[2] + p[2] > 0) == front) {
                dc.drawLine(prev[0], prev[1], p[0], p[1]);
            }
            prev = p;
        }
    }

    function drawClimbingLights(dc as Graphics.Dc, level as Number, sec as Number) as Void {
        var tMax = (level < 12 ? 12 : level) / 100.0;
        for (var k = 0; k < 3; k++) {
            var f = ((sec % 6) / 6.0 + k / 3.0);
            if (f >= 1.0) { f -= 1.0; }
            var p = spiralAt(f * tMax);
            if (p[2] > -0.2) {
                dot(dc, TURQ_GLOW, p[0], p[1], 5);
                dot(dc, TURQ_CORE, p[0], p[1], 2.8);
            }
        }
    }

    function drawEmber(dc as Graphics.Dc, sec as Number) as Void {
        var pulse = sec % 2 == 0;
        rect(dc, pulse ? EMBER : EMBER_DEEP, -40, -46, 40, -44);
        arch(dc, pulse ? EMBER_DEEP : 0x5A1006, 0, -44, 18, 27);
        arch(dc, EMBER, 0, -45, 10, pulse ? 16 : 12);
        dot(dc, 0xFFC080, 0, -50, pulse ? 2.5 : 1.8);
    }

    function drawLightning(dc as Graphics.Dc, sec as Number) as Void {
        var bolts = [-128, -109, -92, -137, 4, -92, -137, 0, -150, 6, 128, -109, 92, -137, 4, 92, -137, 0, -150, 6];
        for (var pass = 0; pass < 2; pass++) {
            dc.setColor(pass == 0 ? TURQ_GLOW : TURQ_CORE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(pass == 0 ? (4.5 * mS).toNumber() : (1.6 * mS).toNumber());
            for (var b = 0; b < bolts.size(); b += 5) {
                var x0 = bolts[b];
                var y0 = bolts[b + 1];
                var dx = bolts[b + 2] - x0;
                var dy = bolts[b + 3] - y0;
                var n = bolts[b + 4];
                var len = Math.sqrt(dx * dx + dy * dy);
                var nx = -dy / len;
                var ny = dx / len;
                var ax = px(x0);
                var ay = py(y0);
                for (var i = 1; i <= n; i++) {
                    var j = i == n ? 0 : (i % 2 == 0 ? 1 : -1) * (3 + ((sec * 31 + b * 7 + i * 13) * 7919) % 7);
                    var f = i.toFloat() / n;
                    var bx = px(x0 + dx * f + nx * j);
                    var by = py(y0 + dy * f + ny * j);
                    dc.drawLine(ax, ay, bx, by);
                    ax = bx;
                    ay = by;
                }
            }
        }
        for (var b = 0; b < bolts.size(); b += 5) {
            dot(dc, TURQ_CORE, bolts[b], bolts[b + 1], 1.8);
        }
        dot(dc, TURQ_CORE, 0, -150, 2.5);
    }

    function drawTimer(dc as Graphics.Dc) as Void {
        var left = mStatus.remainingSeconds;
        var frac = left.toFloat() / mStatus.durationSeconds;
        if (frac > 1.0) { frac = 1.0; }
        var rr = mR - 3 * mS;
        dc.setPenWidth((4 * mS).toNumber());
        dc.setColor(TURQ, Graphics.COLOR_TRANSPARENT);
        if (frac > 0.997) {
            dc.drawCircle(mCx, mCy, rr);
        } else {
            dc.drawArc(mCx, mCy, rr, Graphics.ARC_CLOCKWISE, 90, 90 - frac * 360.0);
        }
        var a = frac * 2.0 * Math.PI;
        dc.setColor(TURQ_CORE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx + rr * Math.sin(a), mCy - rr * Math.cos(a), 3.5 * mS);

        var text = left >= 3600
            ? (left / 3600).format("%d") + ":" + (left / 60 % 60).format("%02d") + ":" + (left % 60).format("%02d")
            : (left / 60).format("%d") + ":" + (left % 60).format("%02d");
        var y = mCy + mR * 0.27;
        var tw = dc.getTextWidthInPixels(text, mSmallFont);
        var g = 5.0 * mS;
        var x = mCx - (tw + 3 * g) / 2.0 + g;
        dc.setColor(TURQ, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x - g, y - 1.4 * g], [x + g, y - 1.4 * g], [x, y]]);
        dc.fillPolygon([[x, y], [x + g, y + 1.4 * g], [x - g, y + 1.4 * g]]);
        dc.drawText(x + 2 * g, y, mSmallFont, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawPreview(dc as Graphics.Dc, text as String) as Void {
        if (!text.equals(mPreviewSource)) {
            mPreviewSource = text;
            mPreviewFit = fitLine(dc, text, mR * 1.05);
        }
        var y = mCy + mR * 0.27;
        var tw = dc.getTextWidthInPixels(mPreviewFit, mSmallFont);
        var g = 3.5 * mS;
        var x = mCx - (tw + 4 * g) / 2.0 + g;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 2 * g, y - 3.5 * g, tw + 6 * g, 7 * g);
        dc.setColor(TURQ, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x, y - 1.6 * g], [x + g, y], [x, y + 1.6 * g], [x - g, y]]);
        dc.setColor(IVORY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + 3 * g, y, mSmallFont, mPreviewFit, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function fitLine(dc as Graphics.Dc, text as String, max as Numeric) as String {
        var nl = text.find("\n");
        if (nl != null) { text = text.substring(0, nl) as String; }
        if (dc.getTextWidthInPixels(text, mSmallFont) <= max) { return text; }
        var lo = 0;
        var hi = text.length();
        while (lo < hi) {
            var mid = (lo + hi + 1) / 2;
            if (dc.getTextWidthInPixels(text.substring(0, mid) + "…", mSmallFont) <= max) { lo = mid; } else { hi = mid - 1; }
        }
        while (lo > 0 && " ".equals(text.substring(lo - 1, lo))) { lo--; }
        return text.substring(0, lo) + "…";
    }

    function meridiem(hour as Number) as String? {
        return System.getDeviceSettings().is24Hour ? null : (hour < 12 ? "AM" : "PM");
    }

    function drawDate(dc as Graphics.Dc, weekday as String, day as String, half as String?) as Void {
        var y = mCy + mR * 0.44;
        var gap = mR * 0.045;
        var w1 = dc.getTextWidthInPixels(weekday, mDateFont);
        var w2 = dc.getTextWidthInPixels(day, mDateFont);
        var w3 = half != null ? gap + dc.getTextWidthInPixels(half, mDateFont) : 0;
        var x = mCx - (w1 + gap + w2 + w3) / 2.0;
        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, mDateFont, weekday, just);
        dc.setColor(IVORY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + w1 + gap, y, mDateFont, day, just);
        if (half != null) {
            dc.setColor(GOLD, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + w1 + gap + w2 + gap, y, mDateFont, half, just);
        }
    }

    function drawAlarm(dc as Graphics.Dc, bell as Numeric, y as Numeric, alarms as String) as Void {
        var just = Graphics.TEXT_JUSTIFY_VCENTER;
        dc.fillCircle(bell, y - 8 * mS, 2 * mS);
        dc.fillCircle(bell, y - mS, 6 * mS);
        dc.fillRectangle(bell - 6 * mS, y - mS, 12 * mS, 6 * mS);
        dc.fillRoundedRectangle(bell - 9 * mS, y + 4 * mS, 18 * mS, 3 * mS, 1);
        dc.fillCircle(bell, y + 9 * mS, 2 * mS);
        dc.drawText(bell + 16 * mS, y, mDateFont, alarms, Graphics.TEXT_JUSTIFY_LEFT | just);
    }

    function drawBattery(dc as Graphics.Dc, level as Number) as Void {
        var y = mCy + mR * 0.585;
        var text = level.toString() + "%";
        var w = mR * 0.10;
        var h = mR * 0.05;
        var gap = mR * 0.03;
        var bolt = mCharging ? mR * 0.05 : 0.0;
        var tw = dc.getTextWidthInPixels(text, mSmallFont);
        var alarms = System.getDeviceSettings().alarmCount.toString();
        var alarmWidth = dc.getTextWidthInPixels(alarms, mDateFont) + 25 * mS;
        var x = mCx - (alarmWidth + 18 * mS + bolt + w + gap + tw) / 2.0;
        dc.setColor(GOLD, Graphics.COLOR_TRANSPARENT);
        drawAlarm(dc, x + 9 * mS, y, alarms);
        x += alarmWidth + 18 * mS;
        var top = y - h / 2.0;
        if (mCharging) {
            var b = mR * 0.012;
            dc.setColor(TURQ, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x + 4 * b, top - b], [x + b, y + 0.3 * b], [x + 2.4 * b, y + 0.3 * b], [x + 1.6 * b, top + h + b],
                            [x + 4.4 * b, y - 0.6 * b], [x + 2.9 * b, y - 0.6 * b]]);
            x += bolt;
        }
        var low = level < 10;
        dc.setColor(GOLD, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(x, top, w, h, 2);
        dc.fillRectangle(x + w, top + h * 0.3, 2, h * 0.4);
        dc.setColor(low ? EMBER : (mCharging ? TURQ : IVORY), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 2, top + 2, (w - 4) * level / 100.0, h - 4);
        dc.setColor(low ? EMBER : IVORY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + w + gap, y, mSmallFont, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function hand(i as Number, s as Decimal, c as Decimal) as Array<Graphics.Point2D> {
        var shape = mHandShapes[i];
        var pts = mHandPts[i];
        var cx = mCx;
        var cy = mCy;
        var n = pts.size();
        for (var k = 0; k < n; k++) {
            var along = shape[2 * k];
            var across = shape[2 * k + 1];
            var p = pts[k];
            p[0] = cx + along * s + across * c;
            p[1] = cy - along * c + across * s;
        }
        return pts;
    }

    function outline(dc as Graphics.Dc, pts as Array<Graphics.Point2D>, pen as Number) as Void {
        dc.setPenWidth((pen * mS + 0.5).toNumber());
        var a = pts[pts.size() - 1];
        for (var k = 0; k < pts.size(); k++) {
            var b = pts[k];
            dc.drawLine(a[0], a[1], b[0], b[1]);
            a = b;
        }
    }

    function drawHands(dc as Graphics.Dc, hourAngle as Decimal, minuteAngle as Decimal, secondAngle as Decimal) as Void {
        var hs = Math.sin(hourAngle);
        var hc = Math.cos(hourAngle);
        var ms = Math.sin(minuteAngle);
        var mc = Math.cos(minuteAngle);
        var ss = Math.sin(secondAngle);
        var sc = Math.cos(secondAngle);

        // The hour hand is open so that the city shows through it.
        var hour = hand(0, hs, hc);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        outline(dc, hour, 9);
        dc.setColor(IVORY, Graphics.COLOR_TRANSPARENT);
        outline(dc, hour, 5);
        dc.fillPolygon(hour.slice(4, 7));
        dc.fillPolygon([hour[0], hour[1], hour[9], hour[10]]);

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(hand(1, ms, mc));
        dc.setColor(IVORY, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(hand(2, ms, mc));
        dc.setColor(GOLD_MID, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(hand(3, ms, mc));

        var tail = -0.17 * mR;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(hand(4, ss, sc));
        dc.fillCircle(mCx + tail * ss, mCy - tail * sc, mR * 0.04);
        dc.setColor(IVORY, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(hand(5, ss, sc));
        dc.fillCircle(mCx + tail * ss, mCy - tail * sc, mR * 0.03);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx + tail * ss, mCy - tail * sc, mR * 0.014);

        dc.fillCircle(mCx, mCy, mR * 0.058);
        dc.setColor(GOLD, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx, mCy, mR * 0.048);
        dc.setColor(IVORY, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx, mCy, mR * 0.026);
        dc.setColor(GOLD_DEEP, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx, mCy, mR * 0.011);
    }

    function drawSleep(dc as Graphics.Dc, hour as Number, min as Number) as Void {
        var digits = [] as Array<Number>;
        var settings = System.getDeviceSettings();
        var h24 = settings.is24Hour;
        var half = h24 ? null : (hour < 12 ? "AM" : "PM");
        if (!h24) {
            hour = hour % 12 == 0 ? 12 : hour % 12;
        }
        if (h24 || hour >= 10) {
            digits.add(hour / 10);
        }
        digits.addAll([hour % 10, min / 10, min % 10]);
        var colonAt = digits.size() - 2;
        var xs = new [digits.size()] as Array<Numeric>;
        var x = 0.0;
        for (var i = 0; i < digits.size(); i++) {
            if (i > 0) { x += i == colonAt ? NIXIE_COLON : NIXIE_GAP; }
            xs[i] = x;
            x += NIXIE[digits[i]][0];
        }
        var left = mCx + (NIXIE_SHIFT_X[min % NIXIE_SHIFT_X.size()] - x / 2.0) * mS;
        var top = mCy + (NIXIE_SHIFT_Y[min % NIXIE_SHIFT_Y.size()] - NIXIE_HEIGHT / 2.0) * mS;
        var colonX = left + (xs[colonAt] - NIXIE_COLON / 2.0) * mS;
        for (var p = 0; p < NIXIE_PENS.size(); p++) {
            var pen = NIXIE_PENS[p] * mS;
            dc.setColor(NIXIE_COLORS[p], Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(pen < 1 ? 1 : (pen + 0.5).toNumber());
            for (var i = 0; i < digits.size(); i++) {
                nixieGlyph(dc, NIXIE[digits[i]], left + xs[i] * mS, top, pen / 2.0);
            }
            dc.fillCircle(colonX, top + 52 * mS, pen / 2.0 + 2.5 * mS);
            dc.fillCircle(colonX, top + 100 * mS, pen / 2.0 + 2.5 * mS);
        }

        var now = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var date = (now.day_of_week as String).toUpper() + " " + now.day.toString() + " " + (now.month as String).toUpper();
        var charge = (System.getSystemStats().battery + 0.5).toNumber();
        var cx = mCx + NIXIE_SHIFT_X[min % NIXIE_SHIFT_X.size()] * mS;
        var y = top + (NIXIE_HEIGHT + 43) * mS;
        var just = Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(0xDB8738, Graphics.COLOR_TRANSPARENT);
        var alarms = settings.alarmCount.toString();
        var battery = charge.toString() + "%";
        var width = dc.getTextWidthInPixels(date, mDateFont) + dc.getTextWidthInPixels(alarms, mDateFont)
            + dc.getTextWidthInPixels(battery, mDateFont) + 70 * mS;
        var bell = cx - width / 2 + dc.getTextWidthInPixels(date, mDateFont) + 32 * mS;
        dc.drawText(cx - width / 2, y, mDateFont, date, Graphics.TEXT_JUSTIFY_LEFT | just);
        drawAlarm(dc, bell, y, alarms);
        dc.setColor(charge < 10 ? EMBER : 0xDB8738, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + width / 2, y, mDateFont, battery, Graphics.TEXT_JUSTIFY_RIGHT | just);
        if (half != null) {
            dc.setColor(0xDB8738, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, top - 30 * mS, mDateFont, half, Graphics.TEXT_JUSTIFY_CENTER | just);
        }

        // Rotate dark scan lines so even overlapping strokes get a break within four minutes.
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        var start = (top - 46 * mS).toNumber();
        var stop = y + 23 * mS;
        for (var row = start - start % 5 + min % 5; row < stop; row += 5) {
            dc.fillRectangle(0, row, mW, 1);
        }
    }

    function nixieGlyph(dc as Graphics.Dc, g as Array<Numeric>, x as Numeric, y as Numeric, cap as Numeric) as Void {
        var s = mS;
        var i = 1;
        while (i < g.size()) {
            var kind = g[i];
            if (kind == 0) {
                var x0 = x + g[i + 1] * s;
                var y0 = y + g[i + 2] * s;
                var x1 = x + g[i + 3] * s;
                var y1 = y + g[i + 4] * s;
                dc.drawLine(x0, y0, x1, y1);
                dc.fillCircle(x0, y0, cap);
                dc.fillCircle(x1, y1, cap);
                i += 5;
            } else if (kind == 1) {
                var cx = x + g[i + 1] * s;
                var cy = y + g[i + 2] * s;
                var r = g[i + 3] * s;
                var a0 = g[i + 4];
                var a1 = g[i + 5];
                dc.drawArc(cx, cy, r, Graphics.ARC_COUNTER_CLOCKWISE, a0, a1);
                for (var k = 4; k <= 5; k++) {
                    var a = g[i + k] * Math.PI / 180.0;
                    dc.fillCircle(cx + r * Math.cos(a), cy - r * Math.sin(a), cap);
                }
                i += 6;
            } else {
                dc.drawCircle(x + g[i + 1] * s, y + g[i + 2] * s, g[i + 3] * s);
                i += 4;
            }
        }
    }
}
