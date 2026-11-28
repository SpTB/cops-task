import fs from 'node:fs/promises';
import path from 'node:path';
import {Presentation,PresentationFile,FileBlob} from 'file:///C:/Users/zajkowskiwk/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/@oai/artifact-tool/dist/artifact_tool.mjs';
const B=String.raw`C:\Users\zajkowskiwk\Documents\cops-task\artifacts\warsaw27\task_v1_colorbar\build`;
const source=await PresentationFile.importPptx(await FileBlob.load(path.join(B,'source.pptx')));
const p=Presentation.create({slideSize:source.slides.getItem(2).size});
const slide=p.slides.add();
const shapes=[];
const palette=['#534268','#426B84','#31968F','#8DBF80','#F0DF7A'];
const x=652,y=608,w=264,h=18;
function shape(name,geometry,left,top,width,height,fill,text='',fontSize=18,align='center'){
 const spec={name:'TaskV1_ColorScale_'+name,geometry,left,top,width,height,fill,text,fontSize,fontFamily:'Calibri',color:'#1E2833',align};shapes.push(spec);
 const el=slide.shapes.add({geometry,name:spec.name,position:{left,top,width,height},fill,line:{fill:'none',width:0}});
 if(text){el.text=text;el.text.style={typeface:'Calibri',fontSize,color:'#1E2833',alignment:align,verticalAlignment:'top',autoFit:'none',insets:0};}
 return el;
}
shape('title','textbox',x-20,y-34,w+40,28,'none','Reward gain (×)',22);
for(let i=0;i<5;i++)shape('band_'+i,'rect',x+i*w/5,y,w/5,h,palette[i]);
for(let i=0;i<=5;i++){
 shape('tick_'+i,'rect',x+i*w/5-.5,y+h,1,5,'#8795A6');
 shape('value_'+i,'textbox',x+i*w/5-26,y+h+9,52,26,'none',['1','1.25','1.5','1.75','2','2.25'][i],18);
}
await fs.writeFile(path.join(B,'colorbar_specs.json'),JSON.stringify({slide:3,slideCount:source.slides.items.length,shapes},null,2));
await (await PresentationFile.exportPptx(p)).save(path.join(B,'colorbar_fragment.pptx'));
console.log('Prepared an editable colorbar matching the native chart bands.');
