import { shelf, saveSheet, removeSheet, downloadSheet, listSheets, safe, tool } from "./sketches.js";
import { drawingGrid, workspace } from "./drawing.js";

const $=id=>document.getElementById(id);
const errors=[
  "", "This drawing is damaged or belongs to another version.", "Choose a square inside the sheet.",
  "Choose an available material.", "Use at most 128 blocks. The last change was skipped.",
  "Draw a block first.", "Start with a block on layer 1.", "Use 1 to 24 characters for the name.",
  "Restore more towers to trace this plan.", "No more changes in that direction.",
  "Face one of your placed blocks before opening Plans. Trace follows blocks joined by a face.",
  "This build is too wide or tall. Trace up to seven blocks on each side."
];

const help='<h2>Drawing controls</h2>'+
  '<p>Start on layer 1. Tap or drag to draw, or use Fill to paint a connected area. Draw over a block to change its material. Erase leaves an empty square. You can also drag with the right mouse button to erase.</p>'+
  '<p>Choose the next layer to work upward. Copy below repeats the layer beneath you. Turn and Flip change one layer. The orbit button only turns the small model.</p>'+
  '<p>The dot marks where the bottom layer rests on the ground. Preview shows the materials and a full-size outline before you build. The drawing stays on your shelf.</p>'+
  '<h3>Keys</h3><p>G focuses the grid. Arrows move, Space paints, Q and E change layers. D draws, F fills and X erases. Control or Command + Z undoes a stroke. Add Shift to redo.</p>'+
  '<h3>Controller</h3><p>On the grid, move with the direction pad. A paints, X erases, shoulders change layers and triggers change material. Y opens Preview. View undoes. Press the left stick to redo. B returns to the buttons. Press the right stick to focus the grid.</p>';

export function drawingBench(engine,specs,leave,construct) {
  const room=$("desk"), input=$("open-drawing");
  let state, entries, index, model, saved, pending, page, epoch=0;
  const editor=drawingGrid(room,(command,level,b,lo,hi)=>{
    const issue=engine.sketchChange(command,level,b,lo,hi);
    if(issue) return editor.refresh(model,saved,errors[issue]);
    update();
  });
  function notice(message) {
    const text=$("sheet-notice");
    text.textContent=message;
    text.classList.add("notice");
    text.scrollIntoView({block:"nearest"});
  }
  function store() {
    saved=saveSheet(index,engine.sketchFile());
  }
  function update(message) {
    model=engine.sketchInfo();
    store();
    editor.refresh(model,saved,message);
  }
  function display(next,markup) {
    editor.cancel();
    epoch++;
    page=next;
    room.dataset.view=next;
    room.innerHTML=markup;
    if(!room.open) room.showModal();
    room.scrollTop=0;
  }
  function library() {
    entries=shelf(engine);
    display("shelf",listSheets(entries,specs,state));
    room.querySelector('[data-draw="new"]:enabled,[data-draw="load"]:enabled')?.focus({preventScroll:true});
  }
  function open(current) {
    state=current;
    document.body.dataset.screen="bench";
    library();
  }
  function resume(reset=false) {
    document.body.dataset.screen="bench";
    display("editor",workspace(model));
    editor.start(model,state,saved,reset);
    editor.focus();
    if(!saved)notice("Storage unavailable. Download a .vplan to keep this drawing.");
  }
  function begin(source,id=-1,bytes=null,title="") {
    const next=id<0?entries.indexOf(null):id;
    if(next<0)return notice("The shelf is full. Remove a drawing to make room first.");
    const code=engine.sketch(source,bytes);
    if(code)return notice(errors[code]);
    index=next;
    if(source!==-3)engine.sketchName(title||"Drawing "+(index+1));
    model=engine.sketchInfo();
    store();
    resume(true);
  }
  function back() {
    if(page==="help") return resume();
    if(page==="editor"||page==="remove")return library();
    room.close();
    document.body.dataset.screen="play";
    leave();
  }
  function rename() {
    const field=$("drawing-title");
    const name=field.value.trim();
    if(name!==model.name){
      const code=engine.sketchName(name);
      if(code) notice(errors[code]);
      else update();
    }
    field.value=model.name;
  }
  function duplicate(){
    const rows=shelf(engine);
    const next=rows.indexOf(null);
    if(next<0)return notice("All eight slots are in use. Download a copy instead.");
    const stem=model.name.replace(/ copy(?: [2-9])?$/u,"");
    let title;
    for(let i=1;i<=rows.length;i++) {
      const suffix=i===1?" copy":" copy "+i;
      title=[...stem].slice(0,24-suffix.length).join("").trimEnd()+suffix;
      if(!rows.some(row=>row?.model?.name===title))break;
    }
    // A new sheet gets its own stroke history, just like an imported one.
    if(engine.sketch(-3,engine.sketchFile()))return notice(errors[1]);
    if(engine.sketchName(title))return notice(errors[7]);
    index=next;
    $("drawing-title").value=title;
    update("Editing a copy. The original stays on your shelf.");
  }
  function askRemoval(i) {
    pending=i;
    const name=entries[i].model?.name||"Damaged drawing";
    display("remove",'<div class="desk-confirm"><h2>Remove drawing?</h2><p><b>'+safe(name)+
      '</b> will leave the shelf. Buildings already in your valley stay in place.</p>'+
      '<div>'+tool("back","Cancel","close","",true)+tool("delete","Remove","remove","",true)+'</div></div>');
    room.querySelector("button").focus();
  }
  input.addEventListener("change",async()=>{
    const file=input.files?.[0];
    input.value="";
    if(!file || !room.open || page!=="shelf")return;
    if(file.size>512 || !file.size)return notice(errors[1]);
    const request=epoch;
    let bytes;
    try {bytes=new Uint8Array(await file.arrayBuffer());}
    catch {}
    if(request!==epoch || !room.open || page!=="shelf")return;
    if(!bytes) return notice(errors[1]);
    begin(-3,-1,bytes);
  });
  room.addEventListener("change",event=>{
    if(page==="editor" && event.target.id==="drawing-title")rename();
  });
  room.addEventListener("cancel",event=>{ event.preventDefault(); back(); });
  room.addEventListener("keydown",event=>{
    if(page==="editor")editor.key(event);
  });
  room.addEventListener("click",event=>{
    const button=event.target.closest("button[data-draw]");
    if(!button || button.disabled)return;
    const action=button.dataset.draw, id=Number(button.dataset.index);
    if(action==="back")return back();
    if(page==="shelf"){
      if(action==="new")begin(-1);
      if(action==="trace")begin(-2,-1,null,"Traced build");
      if(action==="load")begin(-3,id,entries[id].bytes);
      if(action==="template")begin(id,-1,null,specs[id].name);
      if(action==="import")input.click();
      if(action==="remove")askRemoval(id);
      return;
    }
    if(page==="remove"&&action==="delete"){
      const done=removeSheet(pending);
      library();
      if(!done) notice("This browser could not remove that drawing.");
      return;
    }
    if(page!=="editor")return;
    if(action==="help"){
      display("help",'<div class="desk-confirm">'+help+tool("back","Keep drawing","arrow","",true)+'</div>');
      return;
    }
    if(action==="download")return downloadSheet(engine,model.name);
    if(action==="copy")return duplicate();
    if(action==="try"){
      editor.cancel();
      room.close();
      construct({...model,id:specs.length});
      return;
    }
    editor.act(action,id);
  });
  function control(p,menu) {
    if(page!=="editor")return menu(p,room,back);
    if(p.pressed(11))return editor.focus();
    if(p.pressed(3))return room.querySelector('[data-draw="try"]').click();
    if(document.activeElement?.matches("[data-tile]")){
      if(p.pressed(1))return room.querySelector('[data-draw=brush][aria-pressed=true]').focus();
      if(p.pressed(9))return back();
      return editor.control(p);
    }
    menu(p,room,back);
  }
  return {open,resume,control};
}
