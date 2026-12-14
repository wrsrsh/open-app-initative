// One short burst of late callbacks (a save, shader compile or focus change)
// shouldn't make the whole scene blurry. Watch complete groups of frames.
// Step back up only after several seconds with enough room for the extra work.
const levels = [
  { quality: 0, density: .62, limit: 640 },
  { quality: 0, density: .70, limit: 800 },
  { quality: 1, density: .90, limit: 1280 },
  { quality: 2, density: 1.35, limit: 2048 }
];

export function frameBudget() {
  let setting, level;
  let previous = 0, count = 0, late = 0, early = 0, stable = 0;
  return (now, choice, active) => {
    if (choice !== setting) {
      setting = choice;
      level = Math.min(choice + 1, 3);
      previous = 0;
    }
    const elapsed = now - previous;
    const track = active && choice === 3;
    if (!track || !previous || elapsed <= 0 || elapsed > 1000) {
      count = late = early = stable = 0;
    } else {
      if (elapsed > 35) late++;
      if (elapsed < 21) early++;
      if (++count === 10) {
        stable = early >= 9 ? stable + 1 : 0;
        if (late >= 7 && level > 0) level--;
        if (stable === 20 && level < 3) {
          level++;
          stable = 0;
        }
        count = late = early = 0;
      }
    }
    previous = track ? now : 0;
    return levels[level];
  };
}
