// Injected only by the offline browser checks. The app receives a
// standard-mapped sample through its ordinary Gamepad API polling path.
(() => {
  let last = null;
  Object.defineProperty(navigator,"getGamepads",{
    configurable:true, value:() => [null, last]
  });
  window.controllerSample = ({held=[],axes=[0,0,0,0],mapping="standard",disconnect=false}) => {
    last = disconnect ? null : {
      axes, index:1, mapping, connected:true,
      buttons:Array.from({length:17}, (_,i) => ({
        pressed:held.includes(i), value:Number(held.includes(i))
      }))
    };
  };
})();
