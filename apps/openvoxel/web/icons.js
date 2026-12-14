import { colors } from "./engine.js";

const strokes = {
  bench:"M3 20V4h18v16Zm4-4 3-5 3 2 4-6m-4 0h4v4M7 7h1",
  bucket:"M3 11 12 2l9 9-9 9Zm1 0h15M8 4l5 5m5 10 2-3 2 3a2 2 0 1 1-4 0Z",
  erase:"m2 14 11-11 8 8-9 10H9Zm5-5 8 8M9 21h13",
  duplicate:"M8 8h13v13H8Zm8-3V3H3v13h2",
  remove:"M4 6h16M9 6V3h6v3m3 0-1 15H7L6 6m4 4v7m4-7v7",
  undo:"m8 4-6 6 6 6m-5-6h11a6 6 0 0 1 0 12",
  redo:"m16 4 6 6-6 6m5-6H10a6 6 0 0 0 0 12",
  mirror:"M12 2v20M3 5l6 7-6 7Zm18 0-6 7 6 7Z",
  garden:"M12 21v-6m0 1Q4 16 3 8q8 0 9 8Zm0-3q1-9 9-9-1 9-9 9ZM6 21h12",
  wildlife:"M12 10V7m0 3L6 5H3v5l2 3-1 4 2 2h3l3-4 3 4h3l2-2-1-4 2-3V5h-3ZM12 8 9 4m3 4 3-4m-3 6v5",
  arrow:"M4 12h16m-6-6 6 6-6 6",
  settings:"m10 2-.5 2.4-2 .9-2.2-1.1L2.6 8l1.7 1.8-.3 2.3L2 14l2.4 4.1 2.4-.5 2 1.2.6 2.5h5.1l.6-2.5 2-1.2 2.4.5L22 14l-2-1.9-.3-2.3L21.4 8l-2.7-3.8-2.2 1.1-2-.9L14 2Z M15.5 12a3.5 3.5 0 1 0-7 0 3.5 3.5 0 1 0 7 0",
  sound:"M3 9h4l5-5v16l-5-5H3ZM16 8q4 4 0 8M19 5q7 7 0 14",
  muted:"M3 9h4l5-5v16l-5-5H3ZM16 9l6 6m0-6-6 6",
  pause:"M8 5v14m8-14v14",
  world:"M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M2 12h20M12 2c-6 5-6 15 0 20 6-5 6-15 0-20",
  guide:"M12 6v15q-4-4-10-2V4q6-2 10 2Zm0 0q4-4 10-2v15q-6-2-10 2",
  map:"m2 5 7-3 6 3 7-3v17l-7 3-6-3-7 3ZM9 2v17m6-14v17",
  bag:"M6 21h12q3 0 3-3l-1-9q-1-5-8-5T4 9l-1 9q0 3 3 3ZM9 4q0-4 6 0M7 20v-6q0-1 1-1h8q1 0 1 1v6M10 9h4",
  craft:"M4 21l8-11m-5-7q7-1 14 6l-3 4-3-2-9 11ZM4 6l3-3m10 12 4 6M3 3l4 7",
  close:"M5 5l14 14M5 19 19 5",
  home:"m2 11 10-9 10 9m-17-2v12h14V9m-9 12v-7h4v7",
  pin:"M20 10q0 6-8 12Q4 16 4 10a8 8 0 1 1 16 0ZM15 10a3 3 0 1 0-6 0 3 3 0 1 0 6 0",
  edit:"M14 5l5 5M4 16 17 3a3 3 0 0 1 4 4L8 20l-6 2Z",
  cloud:"M6 18h12a4 4 0 1 0-.6-8A6 6 0 0 0 6 10a4 4 0 1 0 0 8Z",
  rain:"M5 14a4 4 0 0 1 .5-8 6 6 0 0 1 12 0A4 4 0 0 1 19 14M9 13l-2 5m7-5-3 8m8-4-1.5 4",
  snow:"M12 2v20M3 7l18 10M3 17 21 7M9 4l3 3 3-3M9 20l3-3 3 3M3 11l4-1V6m10 11v-3l4-1M3 13l4 1v4m10-12v4l4 1",
  lock:"M5 10h14v11H5zM8 10V7a4 4 0 1 1 8 0v3m-4 4v3",
  sun:"M17 12a5 5 0 1 0-10 0 5 5 0 1 0 10 0M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1",
  moon:"M21 15A10 10 0 0 1 9 3a10 10 0 1 0 12 12Z",
  check:"m4 12 5 5 11-11",
  tower:"M5 21h14M7 21V9h10v12M4 9l8-7 8 7ZM12 13v3",
  down:"M12 3v17M5 13l7 7 7-7",
  up:"M12 21V4M5 11l7-7 7 7",
  wing:"M3 18Q4 5 21 3l-2 5-6 2 4 1-3 4-5 1 2 2-8 2Z",
  hand:"M6 14V6a1.6 1.6 0 0 1 3.2 0v5-8a1.5 1.5 0 1 1 3 0v8-7a1.5 1.5 0 0 1 3 0v7-5a1.6 1.6 0 0 1 3.2 0v8q0 7-7 7-4 0-6-4l-3-6q-.6-2 2-1Z",
  cube:"m2 7 10-5 10 5v10l-10 5-10-5ZM2 7l10 5 10-5m-10 5v10",
  upload:"M12 16V2M6 8l6-6 6 6M3 14v7h18v-7",
  download:"M12 2v14m-6-6 6 6 6-6M3 16v5h18v-5",
  camera:"M5 6h2l2-3h6l2 3h2a3 3 0 0 1 3 3v9a3 3 0 0 1-3 3H5a3 3 0 0 1-3-3V9a3 3 0 0 1 3-3Zm11.5 7.5a4.5 4.5 0 1 0-9 0 4.5 4.5 0 1 0 9 0",
  grid:"M3 3h18v18H3ZM9 3v18M15 3v18M3 9h18M3 15h18",
  reset:"M3 11a9 9 0 1 1 2.6 7.3M3 4v7h7",
  lens:"M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0Zm-2 5 6 6",
  plans:"M3 7.5 12 3l9 4.5-9 4.5Zm0 5L12 17l9-4.5M3 17l9 4.5 9-4.5",
  locked:"M5 10h14v11H5ZM8 10V7a4 4 0 0 1 8 0v3m-4 4v3",
  turn:"M4 12a8 8 0 1 1 3 6M4 5v7h7",
  orbit:"M21 10q5 5-5 7.5Q3 19 2 13q0-3 4-4m2 5 4-10 4 10m-1 1 1 3-2 3",
  plus:"M12 3v18M3 12h18"
};
export const icon = name => '<svg class="icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="' + strokes[name] + '"/></svg>';

export function cube(type) {
  const base = colors[type];
  let mark = "";
  if (type === 21) {
    mark = '<path fill="#b6752a" d="M18 0 32 18 18 36 4 18Z"/><path fill="#ffe285" d="M18 3 29 18 18 33 7 18Z"/><path fill="#fffac3" d="M18 7 21 15 27 18 21 21 18 29 15 21 9 18 15 15Z"/>';
  } else {
    mark = '<path fill="' + base + '" d="M18 1 34 9v17l-16 9-16-9V9Z"/>';
    mark += '<path fill="#fff" opacity=".29" d="M18 1 34 9 18 17 2 9Z"/>';
    mark += '<path fill="#151a25" opacity=".32" d="M18 17 34 9v17l-16 9Z"/>';
    if (type === 1) mark += '<path fill="#86533d" d="m2 15 16 8 16-8v11l-16 9-16-9Z"/>';
    if (type === 7 || type === 11) mark += '<path fill="none" stroke="#593425" opacity=".6" d="m2 15 16 8 16-8M2 21l16 8 16-8M7 6l16 8M12 4l16 8"/>';
    if (type === 4) mark += '<path stroke="#613c27" stroke-width="2" d="m6 14v12m4-10v8m4-6v12m8-10v10m8-16v11" opacity=".52"/>';
    if (type === 9) mark += '<path fill="#fff19e" stroke="#824b29" stroke-width="2" d="M3 10l15 8 15-8v15l-15 8-15-8ZM18 18v15"/>';
    if (type === 10) mark += '<path fill="#fff0a2" d="m9 15 4 7-4 6-4-7Zm17 0 4 5-4 7-4-5Z"/>';
    if ([1,2,3,5,6,12,13,14,15].includes(type)) mark += '<path opacity=".27" fill="#fff" d="M6 17h4v5H6Zm6 8h3v3h-3Zm10-4h3v5h-3Zm6-6h3v3h-3ZM13 8h6v3h-6Z"/>';
    if (type === 8) mark += '<path stroke="#efffff" stroke-width="2.2" d="m6 20 5-3m-3 8 7-5m8 7 6-11"/>';
  }
  return '<svg class="cube" viewBox="0 0 36 36" aria-hidden="true">' + mark + '</svg>';
}
