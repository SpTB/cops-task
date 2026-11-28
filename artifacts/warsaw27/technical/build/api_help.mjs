import fs from 'node:fs/promises';
import {FileBlob,PresentationFile} from 'file:///C:/Users/zajkowskiwk/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/@oai/artifact-tool/dist/artifact_tool.mjs';
const p=await PresentationFile.importPptx(await FileBlob.load('C:/Users/zajkowskiwk/Documents/cops-task/artifacts/warsaw27/technical/build/source.pptx'));
console.log(p.help('*',{search:'remove|delete|surface3D|surface',include:['index','examples','notes'],maxChars:18000}).ndjson);
console.log(JSON.stringify({shapeProto:Object.getOwnPropertyNames(Object.getPrototypeOf(p.slides.getItem(4).shapes)),imageProto:Object.getOwnPropertyNames(Object.getPrototypeOf(p.slides.getItem(4).images))}));
