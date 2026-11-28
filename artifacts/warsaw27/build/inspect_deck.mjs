import fs from 'node:fs/promises';
import path from 'node:path';
import { FileBlob, PresentationFile } from 'file:///C:/Users/zajkowskiwk/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/@oai/artifact-tool/dist/artifact_tool.mjs';
const b=String.raw`C:\Users\zajkowskiwk\Documents\cops-task\artifacts\warsaw27\build`;
const src=process.argv[2] ?? path.join(b,'Warsaw27_Opening_Slides_v2_original.pptx');
const out=process.argv[3] ?? path.join(b,'original_renders');
await fs.mkdir(out,{recursive:true});
const p=await PresentationFile.importPptx(await FileBlob.load(src));
console.log(JSON.stringify({slides:p.slides.items.length,masters:p.masters.items.length}));
const inspect=await p.inspect({kind:'slide,textbox,shape,image,layout',maxChars:1000000});
await fs.writeFile(path.join(out,'inspect.json'),JSON.stringify(inspect,null,2));
for (let i=0;i<p.slides.items.length;i++) {
 const blob=await p.export({slide:p.slides.getItem(i),format:'png',scale:1});
 await fs.writeFile(path.join(out,`slide-${i+1}.png`),new Uint8Array(await blob.arrayBuffer()));
 console.log(`rendered ${i+1}`);
}
