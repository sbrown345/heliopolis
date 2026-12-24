const IVORY = "#f4ead5", GOLD_HI = "#f7dd95", GOLD = "#d4a951", GOLD_MID = "#9c7630", GOLD_DEEP = "#5a4015", GOLD_DARK = "#281c08";
const TURQ = "#52f2e2", TURQ_CORE = "#d6fffa", TURQ_GLOW = "#167f78", TURQ_DIM = "#0d302d", EMBER = "#ff5022", EMBER_DEEP = "#801808", STAR = "#dce6ff", STAR_DIM = "#7d88a6";
const SPIRAL_TURNS = 3.5, SPIRAL_STEPS = 98, SCREEN = 466, DAY_SECONDS = 86400;

const DARK = "#0b1020", CARD = "#141c33", PALE = "#d5deef", DIM = "#8190ae";
const SIDES = [-1, 1];

function text(ctx, px, words, x, y, ink = PALE, align = "left", size = 12) {
  ctx.font = `${size * px}px sans-serif`;
  ctx.textAlign = align;
  ctx.lineJoin = "round";
  ctx.lineWidth = 3 * px;
  ctx.strokeStyle = DARK;
  ctx.strokeText(words, x, y);
  ctx.fillStyle = ink;
  ctx.fillText(words, x, y);
}

function background(ctx, [wide, high]) {
  ctx.fillStyle = DARK;
  ctx.fillRect(0, 0, wide, high);
}

function card(ctx, x, y, wide, high, ink = CARD) {
  ctx.fillStyle = ink;
  ctx.beginPath();
  ctx.roundRect(x, y, wide, high, 8);
  ctx.fill();
}

function stroke(ctx, points, ink, width, dash = []) {
  ctx.beginPath();
  for (const [x, y] of points) ctx.lineTo(x, y);
  ctx.setLineDash(dash);
  ctx.strokeStyle = ink;
  ctx.lineWidth = width;
  ctx.stroke();
  ctx.setLineDash([]);
}

// ---- What the watch knows ----

const levelOf = ({ mBattery }) => Math.max(0, Math.min(100, Math.floor(mBattery + 0.5)));
const dialTime = (minutes) => `${Math.floor(minutes / 60) || 12}:${String(minutes % 60).padStart(2, "0")}`;
const clock = (seconds) => `${String(Math.floor(seconds / 3600)).padStart(2, "0")}:${String(Math.floor(seconds / 60) % 60).padStart(2, "0")}`;

/** The app keeps no clock of its own, but its hands do: how far round each points, from 0 to 1. */
function turnOf({ mHandPts, mCx, mCy }, hand, tip) {
  const [x, y] = mHandPts[hand][tip];
  return (Math.atan2(x - mCx, mCy - y) / (2 * Math.PI) + 1) % 1;
}

const [HOUR, HOUR_TIP, SECOND, SECOND_NEAR_TIP] = [0, 5, 5, 1];
const minutesOnDial = (view) => Math.round(turnOf(view, HOUR, HOUR_TIP) * 720) % 720;
const secondOf = (view) => Math.round(turnOf(view, SECOND, SECOND_NEAR_TIP) * 60) % 60;

/** The hands can't tell morning from evening. The stars can, unless both times are day or both night. */
function timesOfDay({ mStatus: { sunrise, sunset, night } }, minutes) {
  const both = [minutes * 60, minutes * 60 + DAY_SECONDS / 2];
  return both.filter((t) => (t < sunrise || t >= sunset) === night);
}

// ---- The city, drawn as HeliopolisView draws it, with the middle of the dial at 0, 0 ----

function fill(ctx, ink, flat) {
  ctx.beginPath();
  for (let i = 0; i < flat.length; i += 2) ctx.lineTo(flat[i], flat[i + 1]);
  ctx.fillStyle = ink;
  ctx.fill();
}

function rect(ctx, ink, x0, y0, x1, y1) {
  ctx.fillStyle = ink;
  ctx.fillRect(Math.min(x0, x1), y0, Math.abs(x1 - x0), y1 - y0);
}

function dot(ctx, ink, x, y, r) {
  ctx.fillStyle = ink;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, 2 * Math.PI);
  ctx.fill();
}

const PROFILE = [[0.62, 0], [0.92, 0.12], [1, 0.28], [0.9, 0.46], [0.62, 0.64], [0.32, 0.8], [0.12, 0.92]];

function onion(c, base, half, tip) {
  const at = (side) => ([w, h]) => [c + side * w * half, base + h * (tip - base)];
  return [...PROFILE.map(at(-1)), [c, tip], ...PROFILE.map(at(1)).reverse()].flat();
}

function dome(ctx, c, base, half, tip, shade, body, light) {
  const h = tip - base;
  fill(ctx, shade, onion(c, base, half, tip));
  fill(ctx, body, onion(c - half * 0.2, base - h * 0.02, half * 0.68, tip - h * 0.2));
  fill(ctx, light, onion(c - half * 0.48, base + h * 0.14, half * 0.2, tip - h * 0.42));
}

function finial(ctx, c, from, to, ink) {
  rect(ctx, ink, c - 0.8, to, c + 0.8, from);
  dot(ctx, ink, c, (from + to) / 2 + 1, 1.8);
}

const STARS = [[-6, -168, 3], [34, -163, 1], [-34, -160, 1], [60, -153, 2], [-50, -156, 1], [-66, -124, 1], [68, -127, 2], [-141, -84, 2], [143, -90, 1], [-157, -60, 1], [156, -64, 3], [-115, -80, 1], [116, -84, 1], [-20, -170, 1], [46, -166, 1], [-28, -132, 1], [30, -128, 2], [-163, -56, 1]];

function drawStars(ctx) {
  for (const [x, y, kind] of STARS) {
    if (kind === 3) fill(ctx, STAR, [x, y - 6, x + 1.2, y - 1.2, x + 6, y, x + 1.2, y + 1.2, x, y + 6, x - 1.2, y + 1.2, x - 6, y, x - 1.2, y - 1.2]);
    else dot(ctx, kind === 2 ? STAR : STAR_DIM, x, y, kind === 2 ? 1.4 : 1);
  }
}

function platform(ctx) {
  fill(ctx, GOLD_MID, [-158, -45, 158, -45, 150, -39, 124, -31, 90, -25, 50, -22, 0, -21, -50, -22, -90, -25, -124, -31, -150, -39]);
  fill(ctx, GOLD_DEEP, [-147, -37, 147, -37, 122, -30, 89, -25, 50, -22.5, 0, -21.5, -50, -22.5, -89, -25, -122, -30]);
  for (let x = -150; x < 150; x += 8) rect(ctx, GOLD_DEEP, x + 2, -43, x + 6, -39.5);
  fill(ctx, GOLD, [0, -22, 4, -17, 0, -11, -4, -17]);
  for (const m of SIDES) dot(ctx, GOLD, 158 * m, -42, 3);
}

function town(ctx) {
  platform(ctx);
  for (const m of SIDES) {
    let c = 52 * m;
    rect(ctx, GOLD_DEEP, c - 8, -75, c + 8, -45);
    rect(ctx, GOLD_MID, c - 10, -77, c + 10, -75);
    dome(ctx, c, -77, 12, -103, GOLD_DARK, GOLD_DEEP, GOLD_MID);
    finial(ctx, c, -103, -110, GOLD_MID);

    rect(ctx, GOLD_MID, 110 * m, -67, 150 * m, -45);
    rect(ctx, GOLD_DEEP, 110 * m, -56, 150 * m, -55);
    rect(ctx, GOLD_HI, 110 * m, -68, 150 * m, -67);
    for (let x = 112; x < 150; x += 8) rect(ctx, GOLD_MID, x * m, -72, (x + 5) * m, -68);

    c = 128 * m;
    rect(ctx, GOLD, c - 6, -83, c + 6, -45);
    rect(ctx, GOLD_HI, c - 6, -83, c - 4, -45);
    rect(ctx, GOLD_DEEP, c + 3, -83, c + 6, -45);
    rect(ctx, GOLD_HI, c - 9, -74, c + 9, -71);
    rect(ctx, GOLD_DEEP, c - 9, -71, c + 9, -70);
    rect(ctx, GOLD_HI, c - 8, -85, c + 8, -83);
    dome(ctx, c, -85, 8, -101, GOLD_MID, GOLD, GOLD_HI);
    finial(ctx, c, -101, -109, GOLD_HI);

    c = 92 * m;
    rect(ctx, GOLD, c - 18, -87, c + 18, -45);
    rect(ctx, GOLD_HI, c - 18, -87, c - 13, -45);
    rect(ctx, GOLD_MID, c + 9, -87, c + 18, -45);
    rect(ctx, GOLD_DEEP, c + 15, -87, c + 18, -45);
    rect(ctx, GOLD_DEEP, c - 18, -81, c + 18, -80);
    rect(ctx, GOLD_MID, c - 20, -51, c + 20, -45);
    rect(ctx, GOLD_HI, c - 22, -91, c + 22, -87);
    rect(ctx, GOLD_DEEP, c - 22, -87, c + 22, -86);
    dome(ctx, c, -91, 22, -127, GOLD_MID, GOLD, GOLD_HI);
    finial(ctx, c, -127, -137, GOLD_HI);
  }
}

function pyramid(ctx, bricks = true) {
  fill(ctx, GOLD, [0, -147, -62, -45, 12, -45]);
  fill(ctx, GOLD_DEEP, [0, -147, 12, -45, 62, -45]);
  for (let k = 0; bricks && k < 8; k++) {
    const y0 = -133 + 11 * k, y1 = y0 + 11, f0 = (y0 + 147) / 102, f1 = (y1 + 147) / 102;
    rect(ctx, GOLD_MID, -62 * f0, y0, 12 * f0, y0 + 1);
    rect(ctx, GOLD_DARK, 12 * f0, y0, 62 * f0, y0 + 1);
    for (let x = -60 + (k % 2) * 5; x < 60; x += 10) {
      if (x > -62 * f0 + 2 && x < 12 * f0 - 2) rect(ctx, GOLD_MID, x, y0 + 1, x + 1, y1);
      else if (x > 12 * f1 + 2 && x < 62 * f0 - 2) rect(ctx, GOLD_DARK, x, y0 + 1, x + 1, y1);
    }
  }
  fill(ctx, GOLD_HI, [0, -147, -62, -45, -59.5, -45, 0, -143]);
  fill(ctx, GOLD_HI, [0, -147, -8.5, -133, 1.6, -133]);
  fill(ctx, GOLD, [0, -147, 1.6, -133, 8.5, -133]);
}

function arch(ctx, ink, x, bottom, w, h) {
  const half = w / 2;
  fill(ctx, ink, [x - half, bottom, x + half, bottom, x + half, bottom - h + w * 0.7, x, bottom - h, x - half, bottom - h + w * 0.7]);
}

const WINDOWS = [[0, -45, 14, 22, 0], [-100, -53, 8, 22, 1], [-84, -53, 8, 22, 1], [84, -53, 8, 22, 2], [100, -53, 8, 22, 2], [-116, -49, 6, 11, 3], [116, -49, 6, 11, 4], [-128, -50, 4, 14, 5], [128, -50, 4, 14, 6], [-143, -49, 6, 11, 7], [143, -49, 6, 11, 8], [-92, -99, 5, 9, 9], [92, -99, 5, 9, 9]];
const GROUPS = 10, LOW = 10;
const groupsLit = (level) => Math.floor((level + 9) / 10);

function windows(ctx, level) {
  const lit = groupsLit(level);
  for (const [x, bottom, w, h, group] of WINDOWS) {
    if (group === 0 && level < LOW) arch(ctx, EMBER_DEEP, x, bottom, w, h);
    else if (group < lit) {
      arch(ctx, TURQ_GLOW, x, bottom + 1.5, w + 3, h + 3);
      arch(ctx, TURQ, x, bottom, w, h);
    } else arch(ctx, TURQ_DIM, x, bottom, w, h);
  }
}

/** A point on the coil and how far it is in front of the pyramid. */
function spiralAt(t) {
  const y = -52 - t * 91, rho = ((62 * (y + 147)) / 102) * 1.06 + 2, turn = t * SPIRAL_TURNS * 2 * Math.PI - Math.PI / 2, c = Math.cos(turn);
  return [rho * Math.sin(turn), y + rho * 0.15 * c, c];
}

function coilOf(top) {
  const out = [];
  if (top <= 0) return out;
  for (let i = 0; i <= SPIRAL_STEPS; i++) {
    out.push(spiralAt(Math.min(i / SPIRAL_STEPS, top)));
    if (i / SPIRAL_STEPS >= top) break;
  }
  return out;
}

function coil(ctx, points, front) {
  if (!points.length) return;
  for (const [ink, wide] of front ? [[TURQ_GLOW, 5], [TURQ, 2]] : [[TURQ_GLOW, 2]]) {
    ctx.beginPath();
    for (let i = 1; i < points.length; i++) {
      const [a, b] = [points[i - 1], points[i]];
      if (a[2] + b[2] > 0 !== front) continue;
      ctx.moveTo(a[0], a[1]);
      ctx.lineTo(b[0], b[1]);
    }
    ctx.strokeStyle = ink;
    ctx.lineWidth = wide;
    ctx.stroke();
  }
  const [x, y, ahead] = points.at(-1);
  if (ahead > 0 !== front) return;
  dot(ctx, front ? TURQ_GLOW : TURQ_DIM, x, y, 4.5);
  dot(ctx, front ? TURQ_CORE : TURQ_GLOW, x, y, 2.6);
}

function batteryLights(ctx, level) {
  windows(ctx, level);
  coil(ctx, coilOf(level / 100), true);
  rect(ctx, GOLD_HI, -160, -46, 160, -44);
  if (level < 100) return;
  dot(ctx, GOLD, 0, -147, 5);
  fill(ctx, "#fff6d8", [0, -162, 2, -149, 15, -147, 2, -145, 0, -134, -2, -145, -15, -147, -2, -149]);
}

function climbingLights(ctx, level, second) {
  for (let k = 0; k < 3; k++) {
    const [x, y, ahead] = spiralAt((((second % 6) / 6 + k / 3) % 1) * (Math.max(level, 12) / 100));
    if (ahead <= -0.2) continue;
    dot(ctx, TURQ_GLOW, x, y, 5);
    dot(ctx, TURQ_CORE, x, y, 2.8);
  }
}

function ember(ctx, second) {
  const pulse = second % 2 === 0;
  rect(ctx, pulse ? EMBER : EMBER_DEEP, -40, -46, 40, -44);
  arch(ctx, pulse ? EMBER_DEEP : "#5a1006", 0, -44, 18, 27);
  arch(ctx, EMBER, 0, -45, 10, pulse ? 16 : 12);
  dot(ctx, "#ffc080", 0, -50, pulse ? 2.5 : 1.8);
}

const BOLTS = [[-128, -109, -92, -137, 4], [-92, -137, 0, -150, 6], [128, -109, 92, -137, 4], [92, -137, 0, -150, 6]];

function lightning(ctx, second) {
  for (const [ink, wide] of [[TURQ_GLOW, 4.5], [TURQ_CORE, 1.6]]) {
    BOLTS.forEach(([x0, y0, x1, y1, n], b) => {
      const dx = x1 - x0, dy = y1 - y0, long = Math.hypot(dx, dy), points = [[x0, y0]];
      for (let i = 1; i <= n; i++) {
        const out = i === n ? 0 : (i % 2 === 0 ? 1 : -1) * (3 + (((second * 31 + b * 35 + i * 13) * 7919) % 7));
        points.push([x0 + (dx * i) / n - (dy / long) * out, y0 + (dy * i) / n + (dx / long) * out]);
      }
      stroke(ctx, points, ink, wide);
    });
  }
  for (const [x, y] of BOLTS) dot(ctx, TURQ_CORE, x, y, 1.8);
  dot(ctx, TURQ_CORE, 0, -150, 2.5);
}

function city(ctx, level, bricks) {
  town(ctx);
  coil(ctx, coilOf(level / 100), false);
  pyramid(ctx, bricks);
  batteryLights(ctx, level);
  if (level < LOW) ember(ctx, 0);
}

// ---- City: the layers pulled apart, and what switches each one on ----

const CITY = [800, 690];
const SHEET = { left: -166, right: 166, top: -178, bottom: -8 }, FIRST = { x: 119, y: 280 }, STEP = { x: 141, y: 27 };
const LEAN = [0.64, 0.15, 0, 1.15];
const ON = "#7dffb0";

const faded = (ctx, on, paint) => {
  ctx.globalAlpha = on ? 1 : 0.16;
  paint();
  ctx.globalAlpha = 1;
};

function sheets(view) {
  const level = levelOf(view), second = secondOf(view), { mCharging: charging, mStatus: { night, reply } } = view, low = level < LOW;
  const lit = low ? 0 : groupsLit(level);
  return [
    { name: "Stars", paint: (ctx) => faded(ctx, night, () => drawStars(ctx)), says: [["Out from sunset"], ["to sunrise"], [night ? "out now" : "gone: it is day", night ? ON : DIM]] },
    { name: "Town", paint(ctx) { town(ctx); coil(ctx, coilOf(level / 100), false); }, says: [["Always there. The back"], ["of the coil is behind"], ["the pyramid"]] },
    { name: "Pyramid", paint: (ctx) => pyramid(ctx), says: [["Always there"]] },
    { name: "Battery lights", paint: (ctx) => batteryLights(ctx, level), says: [[`${level}% battery:`], [low ? "no windows lit" : `${lit} of ${GROUPS} window sets lit`, low ? EMBER : TURQ], [`coil ${level}% of the way up`, TURQ]] },
    {
      name: "Moving lights",
      paint(ctx) {
        faded(ctx, charging, () => climbingLights(ctx, level, second));
        faded(ctx, low, () => ember(ctx, second));
        faded(ctx, reply, () => lightning(ctx, second));
      },
      says: [["Charging: climbers", charging ? ON : DIM], ["Below 10%: ember", low ? ON : DIM], ["Message: lightning", reply ? ON : DIM]],
    },
  ];
}

function drawSheet(ctx, px, { paint }, i) {
  const { left, right, top, bottom } = SHEET;
  ctx.save();
  ctx.translate(FIRST.x + i * STEP.x, FIRST.y + i * STEP.y);
  ctx.transform(...LEAN, 0, 0);
  ctx.beginPath();
  ctx.rect(left, top, right - left, bottom - top);
  ctx.fillStyle = "#1b254548";
  ctx.fill();
  ctx.strokeStyle = "#5b6c99";
  ctx.lineWidth = px;
  ctx.stroke();
  paint(ctx);
  ctx.restore();
}

const DAY = { x: 30, y: 598, wide: 740, high: 30 };

function drawDay(ctx, px, view) {
  const { x, y, wide, high } = DAY, { sunrise, sunset } = view.mStatus, at = (seconds) => x + (seconds / DAY_SECONDS) * wide;
  ctx.fillStyle = "#1c2a5c";
  ctx.fillRect(x, y, wide, high);
  for (let i = 0; i < 90; i++) dot(ctx, i % 3 ? STAR_DIM : STAR, x + ((i * i * 73) % wide), y + 3 + ((i * 17) % (high - 6)), 0.9);
  ctx.fillStyle = "#e3b95c";
  ctx.fillRect(at(sunrise), y, at(sunset) - at(sunrise), high);
  for (let hour = 0; hour <= 24; hour += 6) text(ctx, px, String(hour), at(hour * 3600), y + high + 17, DIM, "center", 11);
  for (const [seconds, name] of [[sunrise, "sunrise"], [sunset, "sunset"]]) text(ctx, px, `${name} ${clock(seconds)}`, Math.max(x + 45, Math.min(x + wide - 45, at(seconds))), y - 7, GOLD_HI, "center");
  const times = timesOfDay(view, minutesOnDial(view));
  for (const seconds of times) {
    stroke(ctx, [[at(seconds), y - 3], [at(seconds), y + high + 3]], "#fff", 3 * px);
    dot(ctx, "#fff", at(seconds), y + high / 2, 5);
  }
  text(ctx, px, `${view.mSleep ? "When it fell asleep the hands said" : "The hands say"} ${times.map(clock).join(" or ")}. ${view.mStatus.night ? "That is night, so the stars are out." : "That is day, so there are no stars."}`, x, y + high + 40);
}

const cityTab = {
  name: "City",
  size: () => CITY,
  draw(ctx, { view }, px) {
    const layers = sheets(view);
    background(ctx, CITY);
    text(ctx, px, "The city, pulled apart", 14, 26, "#fff", "left", 15);
    if (view.mSleep) text(ctx, px, "asleep: this is how you left it", 786, 26, "#ffb54a", "right");
    layers.forEach((sheet, i) => drawSheet(ctx, px, sheet, i));
    const top = 462;
    layers.forEach(({ name, says }, i) => {
      const x = 14 + i * 157;
      card(ctx, x, top, 150, 88);
      text(ctx, px, `${i + 1}. ${name}`, x + 10, top + 20, "#fff", "left", 13);
      says.forEach(([words, ink = PALE], row) => text(ctx, px, words, x + 10, top + 40 + row * 17, ink));
    });
    stroke(ctx, [[14, 446], [14, 454], [635, 454], [635, 446]], DIM, px);
    text(ctx, px, "Painted once, then kept until the battery or the sun changes it", 324, 444, DIM, "center");
    stroke(ctx, [[642, 446], [642, 454], [792, 454], [792, 446]], DIM, px);
    text(ctx, px, "Painted every second", 717, 444, DIM, "center");
    drawDay(ctx, px, view);
  },
};

// ---- Battery: what each window and each turn of the coil stands for ----

const BATTERY = [800, 690], BIG = { x: 350, y: 388, zoom: 2.02 }, RULER = 176;
const STAGES = [[5, "Below 10%"], [10, "10%"], ...Array.from({ length: 8 }, (_, i) => [20 + i * 10, `${11 + i * 10} to ${20 + i * 10}%`]), [99, "91 to 99%"], [100, "100%"]];
const stageOf = (level) => (level < LOW ? 0 : level === 100 ? 11 : level > 90 ? 10 : Math.ceil(level / 10));
const lightsAt = (group) => (group === 0 ? LOW : group * 10 + 1);

function drawRuler(ctx, px, level) {
  const { zoom } = BIG, high = (share) => -52 - share * 91, [x, y] = level > 0 ? spiralAt(level / 100) : [0, high(0)];
  stroke(ctx, [[x + 5, y], [RULER, high(level / 100)]], TURQ, (1.5 * px) / zoom, [3, 3]);
  stroke(ctx, [[RULER, high(0)], [RULER, high(1)]], DIM, (2 * px) / zoom);
  for (let tenth = 0; tenth <= 10; tenth++) stroke(ctx, [[RULER, high(tenth / 10)], [RULER + 4, high(tenth / 10)]], DIM, (1.5 * px) / zoom);
  for (const share of [0, 50, 100]) if (Math.abs(share - level) > 7) text(ctx, px / zoom, `${share}%`, RULER + 7, high(share / 100) + 2, DIM);
  dot(ctx, TURQ_CORE, RULER, high(level / 100), 3);
  text(ctx, px / zoom, `${level}%`, RULER + 7, high(level / 100) + 3, TURQ, "left", 17);
}

const batteryTab = {
  name: "Battery",
  size: () => BATTERY,
  draw(ctx, { view }, px) {
    const level = levelOf(view), now = stageOf(level), { zoom } = BIG;
    background(ctx, BATTERY);
    text(ctx, px, `The city is a battery gauge. It says ${level}%`, 14, 26, "#fff", "left", 15);
    text(ctx, px, "Each window goes dark below the number beside it. The coil climbs as high as the charge.", 14, 46, DIM);
    ctx.save();
    ctx.translate(BIG.x, BIG.y);
    ctx.scale(zoom, zoom);
    city(ctx, level);
    for (const [x, bottom, , high, group] of WINDOWS) {
      const lit = group < groupsLit(level) && level >= LOW, ink = lit ? TURQ : DIM, up = group === 9;
      if (up) { text(ctx, px / zoom, `${lightsAt(group)}%`, x + Math.sign(x) * 25, bottom - high - 3, ink, "center"); continue; }
      if (x === -84 || x === 100) continue;
      const pair = group === 1 ? x + 8 : group === 2 ? x + 8 : x;
      const lower = group === 5 || group === 6 ? 8 : 0;
      stroke(ctx, [[pair, bottom + 3], [pair, lower - 10]], ink, px / zoom);
      text(ctx, px / zoom, `${lightsAt(group)}%`, pair, lower - 2, ink, "center", 12);
    }
    drawRuler(ctx, px, level);
    ctx.restore();

    STAGES.forEach(([shown, name], i) => {
      const x = 14 + (i % 6) * 130, y = 428 + Math.floor(i / 6) * 124, chosen = i === now;
      card(ctx, x, y, 122, 114, chosen ? "#17443f" : CARD);
      ctx.save();
      ctx.translate(x + 61, y + 88);
      ctx.scale(0.35, 0.35);
      city(ctx, shown, false);
      ctx.restore();
      text(ctx, px, name, x + 61, y + 102, chosen ? TURQ_CORE : DIM, "center");
    });
  },
};

// ---- Sleep: how the dim digits are made, and why they wander ----

const SLEEP = [800, 690];
const NIXIE_HEIGHT = 150, NIXIE_GAP = 16, NIXIE_COLON = 40;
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
  [76, 0, 14, 150, 70.9, 57, 2, 38, 38, 38],
];
const NIXIE_COLORS = ["#3a1404", "#9c4318", "#ffb54a"], NIXIE_PENS = [9, 5.6, 2.4];
const NIXIE_SHIFT_X = [-10, 4, -4, 10], NIXIE_SHIFT_Y = [-15, 3, -9, 9, -3, 15, -12, 6, -6, 12, 0], PLACES = 44;
const AMBER = "#ffb54a";

const shiftAt = (minute) => [NIXIE_SHIFT_X[minute % NIXIE_SHIFT_X.length], NIXIE_SHIFT_Y[minute % NIXIE_SHIFT_Y.length]];

function glyph(path, digit, x, y) {
  const g = NIXIE[digit];
  for (let i = 1; i < g.length;) {
    if (g[i] === 0) {
      path.moveTo(x + g[i + 1], y + g[i + 2]);
      path.lineTo(x + g[i + 3], y + g[i + 4]);
      i += 5;
    } else if (g[i] === 1) {
      const [, cx, cy, r, from, to] = g.slice(i, i + 6), start = (-from * Math.PI) / 180;
      path.moveTo(x + cx + r * Math.cos(start), y + cy + r * Math.sin(start));
      path.arc(x + cx, y + cy, r, start, (-to * Math.PI) / 180, true);
      i += 6;
    } else {
      path.moveTo(x + g[i + 1] + g[i + 3], y + g[i + 2]);
      path.arc(x + g[i + 1], y + g[i + 2], g[i + 3], 0, 2 * Math.PI);
      i += 4;
    }
  }
}

/** The strokes of a time and its colon's dots, around the middle of the dial. */
function digitsAt(minutes, [shiftX, shiftY]) {
  const hour = Math.floor(minutes / 60) % 12 || 12, minute = minutes % 60, path = new Path2D();
  const digits = [...String(hour), Math.floor(minute / 10), minute % 10].map(Number), colonAt = digits.length - 2, starts = [];
  let x = 0;
  digits.forEach((digit, i) => {
    if (i > 0) x += i === colonAt ? NIXIE_COLON : NIXIE_GAP;
    starts.push(x);
    x += NIXIE[digit][0];
  });
  const left = shiftX - x / 2, top = shiftY - NIXIE_HEIGHT / 2, colon = left + starts[colonAt] - NIXIE_COLON / 2;
  digits.forEach((digit, i) => glyph(path, digit, left + starts[i], top));
  return { path, dots: [[colon, top + 52], [colon, top + 100]] };
}

function glow(ctx, { path, dots }, passes) {
  ctx.lineCap = "round";
  for (let p = 0; p < passes; p++) {
    ctx.strokeStyle = NIXIE_COLORS[p];
    ctx.lineWidth = NIXIE_PENS[p];
    ctx.stroke(path);
    for (const [x, y] of dots) dot(ctx, NIXIE_COLORS[p], x, y, NIXIE_PENS[p] / 2 + 2.5);
  }
  ctx.lineCap = "butt";
}

function scanLines(ctx, minute, x, y, wide, high) {
  ctx.fillStyle = "#000";
  for (let row = y + (minute % 5); row < y + high; row += 5) ctx.fillRect(x, row, wide, 1);
}

function dial(ctx, px, x, y, wide, paint) {
  const r = SCREEN / 2, rim = () => { ctx.beginPath(); ctx.arc(0, 0, r, 0, 2 * Math.PI); };
  ctx.save();
  ctx.translate(x + wide / 2, y + wide / 2);
  ctx.scale(wide / SCREEN, wide / SCREEN);
  ctx.save();
  rim();
  ctx.fillStyle = "#000";
  ctx.fill();
  ctx.clip();
  paint();
  ctx.restore();
  rim();
  ctx.strokeStyle = "#5b6c99";
  ctx.lineWidth = (1.5 * px * SCREEN) / wide;
  ctx.stroke();
  ctx.restore();
}

function anHourOf(minutes, shift) {
  const image = new OffscreenCanvas(SCREEN, SCREEN), ctx = image.getContext("2d");
  ctx.translate(SCREEN / 2, SCREEN / 2);
  ctx.globalCompositeOperation = "lighter";
  ctx.strokeStyle = "rgb(30 13 4)";
  ctx.lineWidth = NIXIE_PENS[1];
  for (let i = 0; i < 60; i++) {
    const { path, dots } = digitsAt((minutes + i) % 720, shift((minutes + i) % 60));
    for (const [x, y] of dots) { path.moveTo(x + 4, y); path.arc(x, y, 4, 0, 2 * Math.PI); }
    ctx.stroke(path);
  }
  return image;
}

const wear = new Map();

/** The hour from this minute on, standing still and moving. It only changes with the minute, and takes longer to draw than a frame. */
function wearFrom(minutes) {
  if (!wear.has(minutes)) {
    wear.clear();
    wear.set(minutes, [anHourOf(minutes, () => shiftAt(minutes % 60)), anHourOf(minutes, shiftAt)]);
  }
  return wear.get(minutes);
}

function drawPlaces(ctx, px, x, y, minute) {
  const at = (m) => { const [across, down] = shiftAt(m); return [x + 75 + across * 5, y + 72 + down * 3.6]; };
  for (let m = 0; m < PLACES; m++) dot(ctx, "#8a5a24", ...at(m), 3);
  stroke(ctx, [at(minute), at(minute + 1)], "#fff", 1.5 * px, [3 * px, 3 * px]);
  dot(ctx, AMBER, ...at(minute), 6);
}

const sleepTab = {
  name: "Sleep",
  size: () => SLEEP,
  draw(ctx, { view }, px) {
    const minutes = minutesOnDial(view), minute = minutes % 60, here = digitsAt(minutes, shiftAt(minute));
    background(ctx, SLEEP);
    text(ctx, px, "Why the time wanders while the watch sleeps", 14, 26, "#fff", "left", 15);
    text(ctx, px, "A screen like this wears out where it stays lit, so the digits move every minute.", 14, 46, DIM);
    const now = dialTime(minutes), [still, moving] = wearFrom(minutes);
    [
      [view.mSleep ? `Asleep since ${now}` : `If it slept now, at ${now}`, "drawn in 12-hour time", () => { glow(ctx, here, 3); scanLines(ctx, minute, -233, -120, 466, 240); }],
      ["An hour, if it stood still", "yellow: lit for most of it", () => ctx.drawImage(still, -233, -233)],
      ["An hour, as it really is", "the light is spread out", () => ctx.drawImage(moving, -233, -233)],
    ].forEach(([name, note, paint], i) => {
      const x = 14 + i * 260;
      dial(ctx, px, x, 66, 252, paint);
      text(ctx, px, name, x + 126, 340, "#fff", "center", 13);
      text(ctx, px, note, x + 126, 358, DIM, "center");
    });

    const digit = minute % 10, single = new Path2D(), top = 420;
    glyph(single, digit, -NIXIE[digit][0] / 2, -NIXIE_HEIGHT / 2);
    text(ctx, px, `One digit is the same line three times, then dark rows`, 14, top - 18, "#fff", "left", 13);
    ["Wide and dark", "Narrower", "Thin and bright", "Minus every fifth row"].forEach((name, i) => {
      const x = 14 + i * 156;
      card(ctx, x, top, 148, 186, "#000");
      ctx.save();
      ctx.translate(x + 74, top + 93);
      glow(ctx, { path: single, dots: [] }, Math.min(i + 1, 3));
      if (i === 3) scanLines(ctx, minute, -74, -90, 148, 180);
      ctx.restore();
      text(ctx, px, name, x + 74, top + 206, PALE, "center");
    });
    const x = 14 + 4 * 156;
    card(ctx, x, top, 148, 186);
    drawPlaces(ctx, px, x, top + 18, minute);
    text(ctx, px, `${PLACES} places, one a minute`, x + 74, top + 206, PALE, "center");
    text(ctx, px, "The dark rows step down each minute too, so every point gets a rest even where the strokes overlap.", 14, top + 240, DIM);
  },
};

export default [cityTab, batteryTab, sleepTab];
