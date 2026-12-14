// Short pitch envelopes and arpeggios, with no audio asset downloads.
export function createAudio(){
  let audio;
  let enabled=false;
  function enable(on){
    enabled=on;
    try{
      if(!on){audio?.suspend().catch(()=>{});return;}
      audio??=new AudioContext();
      audio.resume().catch(()=>{});
    }catch{/* Browser audio is optional. */}
  }
  function tone(hz,to,duration,delay=0,shape="sine",volume=.065){
    if(!enabled||!audio)return;
    const osc=audio.createOscillator(),gain=audio.createGain();
    const t=audio.currentTime+delay;
    osc.type=shape;
    osc.frequency.setValueAtTime(hz,t);
    osc.frequency.exponentialRampToValueAtTime(to,t+duration);
    gain.gain.setValueAtTime(.0001,t);
    gain.gain.exponentialRampToValueAtTime(volume,t+.009);
    gain.gain.exponentialRampToValueAtTime(.0001,t+duration);
    osc.connect(gain).connect(audio.destination);
    osc.start(t);osc.stop(t+duration+.01);
  }
  function cue(id,index=-1){
    if(id===1)tone(165,68,.14,0,"triangle",.087);
    else if(id===2)tone(286,780,.24);
    else if(id===3)tone(182,97,.21,0,"triangle");
    else if(id>=4&&id<=6)tone(219,1187,.50,0,"triangle",.09);
    else if(id===7){tone(784,784,.35);tone(1175,1175,.43,.069);}
    else if(id===10||id===12){
      const notes=id===12?[392,494,587,784,988,1175]:[523,659,784];
      notes.forEach((f,i)=>tone(f,f,1.05,i*.106,"triangle",.072));
    }else if(id===13){
      tone(247,1245,.44,0,"triangle",.085);
      tone(988,1568,.39,.075,"sine",.050);
    }else if(id===14){
      const key=[392,440,494,523,587,659,740,784][index]??523;
      tone(key,key,1.12,0,"sine",.10);
      tone(key*2.72,key*2.72,.43,0,"sine",.042);
      tone(key*2,key*2,.74,.08,"sine",.046);
    }else if(id>0)tone(392,165,.38);
  }
  return {enable,cue};
}
