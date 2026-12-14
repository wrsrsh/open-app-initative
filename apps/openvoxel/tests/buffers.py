"""Verify each packed terrain corner and the transition to wide indices."""

from playwright.sync_api import sync_playwright

from play import host


def main():
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            page = browser.new_page()
            page.goto(f"http://127.0.0.1:{server.server_port}/engine.js")
            rows = page.evaluate("""async () => {
                const { createEngine } = await import("./engine.js");
                const { renderView } = await import("./view.js");
                const engine = await createEngine();
                const canvas = document.createElement("canvas");
                canvas.width = 512;
                canvas.height = 320;
                const gl = canvas.getContext("webgl2", {alpha:false, antialias:false});
                const upload = gl.bufferData.bind(gl);
                const draw = gl.drawElements.bind(gl);
                const source = engine.mesh;
                let padding, faceData, faces, vertexBytes, narrow, wide;
                let indices = 0;
                function verify(bytes) {
                    const data = new Uint8Array(bytes.buffer, bytes.byteOffset, bytes.byteLength);
                    const count = faceData.length / 12;
                    if (data.length !== count*4*8) throw Error("Unexpected vertex stride");
                    for (let i=0; i<count; i++) {
                        const a=i*12;
                        for (let k=0; k<4; k++) {
                            const b=(4*i+k)*8;
                            if (faceData[a]!==data[b] || faceData[a+1]!==data[b+1] ||
                                faceData[a+2]!==data[b+2] || faceData[a+3] !== (data[b+3]&7) ||
                                faceData[a+4]!==data[b+4] || faceData[a+5]!==data[b+5] ||
                                faceData[a+6]!==data[b+6] || faceData[a+7] !== (data[b+3]>>3) ||
                                faceData[a+8+k]!==data[b+7]) {
                                throw Error("Changed face "+i+" corner "+k);
                            }
                        }
                    }
                    faces+=count;
                    vertexBytes+=data.byteLength;
                }
                gl.bufferData=(target,data,usage,...rest)=>{
                    if (target===gl.ELEMENT_ARRAY_BUFFER) indices+=data.byteLength;
                    if (target===gl.ARRAY_BUFFER && faceData) verify(data);
                    upload(target,data,usage,...rest);
                };
                engine.mesh=submit=>source((id,layer,data)=>{
                    // Repeating solid faces at exactly the same depth must
                    // not alter the color, shadow or reflected silhouette.
                    if (padding && id===67 && layer===0) {
                        const copy=new Uint8Array(padding*12);
                        if (!data.length || data.length>copy.length) throw Error("Unexpected chunk");
                        for (let i=0; i<copy.length; i+=data.length) {
                            copy.set(data.subarray(0,copy.length-i),i);
                        }
                        data=copy;
                    }
                    faceData=data;
                    submit(id,layer,data);
                    faceData=null;
                });
                gl.drawElements=(mode,n,type,offset)=>{
                    if (type===gl.UNSIGNED_INT) wide++;
                    else if (type===gl.UNSIGNED_SHORT) narrow++;
                    else throw Error("Unsupported index format");
                    draw(mode,n,type,offset);
                };
                const render=renderView(canvas,engine);
                const result=[];
                let original;
                for (padding of [0,16383,16384,86016,0]) {
                    faces=vertexBytes=narrow=wide=0;
                    engine.start(7031,1);
                    render(engine.state(),2);
                    const frame=new Uint8Array(canvas.width*canvas.height*4);
                    gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,frame);
                    if (gl.getError() || gl.isContextLost()) throw Error("WebGL failed");
                    if (!original) original=frame;
                    if (frame.some((v,i)=>v!==original[i])) throw Error("Different image at "+padding);
                    result.push({padding,faces,vertexBytes,indices,narrow,wide});
                }
                return result;
            }""")
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    for i, row in enumerate(rows):
        assert row["narrow"] > 0
        assert (row["wide"] > 0) == (row["padding"] > 16383), row
        assert row["faces"] > 0 and row["vertexBytes"] == row["faces"] * 32, row
        assert row["indices"] == 16383 * 12 + (86016 * 24 if i >= 2 else 0), row
        print(row)
    assert rows[0]["vertexBytes"] == rows[-1]["vertexBytes"]


if __name__ == "__main__":
    main()
