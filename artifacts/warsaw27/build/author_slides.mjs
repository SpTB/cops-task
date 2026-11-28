import fs from 'node:fs/promises';
import path from 'node:path';
import {FileBlob,PresentationFile} from 'file:///C:/Users/zajkowskiwk/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/@oai/artifact-tool/dist/artifact_tool.mjs';
const B=String.raw`C:\Users\zajkowskiwk\Documents\cops-task\artifacts\warsaw27\build`;
const p=await PresentationFile.importPptx(await FileBlob.load(path.join(B,'Warsaw27_Opening_Slides_v2_original.pptx')));
const C={ink:'#1E2833',blue:'#3B74AE',green:'#2D9D5C',orange:'#D86627',gray:'#8795A6'};
const fontPolicy={basis:'reference',families:['Calibri'],referencePath:path.join(B,'Warsaw27_Opening_Slides_v2_original.pptx')};
const config={
 5:{title:'Continuous visual tracking',movie:{left:72,top:176,width:440,height:440}},
 6:{title:'Adding choice',movie:{left:72,top:176,width:440,height:440}},
 7:{title:'Adding a reward landscape',movie:{left:72,top:176,width:440,height:440}},
 8:{title:'Adding perceptual uncertainty',movie:{left:72,top:214,width:432,height:432}}
};
function txt(s,name,text,x,y,w,h,size=28,color=C.ink,bold=false,align='left',italic=false){
 const t=s.shapes.add({geometry:'textbox',name:'W27_'+name,position:{left:x,top:y,width:w,height:h},fill:'none',line:{fill:'none',width:0}});
 t.text=text;t.text.style={fontSize:size,typeface:'Calibri',color,bold,italic,alignment:align,verticalAlignment:'top',autoFit:'none',wrap:'square',insets:0};
 return t;
}
async function img(s,name,file,x,y,w,h){
 return s.images.add({blob:new Uint8Array(await fs.readFile(path.join(B,file))),contentType:'image/png',alt:'W27_'+name,position:{left:x,top:y,width:w,height:h},fit:'contain'});
}
for (let n=5;n<=8;n++){
 const s=p.slides.getItem(n-1),c=config[n];
 for(const sh of s.shapes.items){
  if(sh.name==='Title 1')sh.text=c.title;
  else if(sh.name?.startsWith('TextBox'))sh.text='';
 }
 s.images.items[0].frame=c.movie;
}
let s=p.slides.getItem(4);
txt(s,'single_target_heading','One moving target',584,190,624,48,32,C.blue,true);
txt(s,'single_target_body','Gaze follows the target continuously.',584,240,624,74,28);
txt(s,'accuracy_heading','Tracking accuracy earns points',584,332,624,48,32,C.green,true);
txt(s,'accuracy_body','Closer gaze accumulates points faster.',584,382,624,76,28);
txt(s,'reward_heading','A threshold triggers reward',584,478,624,48,32,C.green,true);
txt(s,'reward_body','The score builds continuously.\nCrossing the threshold delivers a reward.',584,528,624,96,28);
s.speakerNotes.text='We need behavior that unfolds continuously, so we begin with a single moving texture patch and measure gaze as the animal follows it. Tracking accuracy determines how quickly points accumulate. Whenever the accumulated score exceeds a threshold, the animal receives a reward.\n\nSources: opening.docx, task construction section after [FROM HERE]. Existing embedded movie t1_rew, also available in cops-task/demo/movies/t1_rew.mp4. Mechanics: runTrialTaskCoPsx.m, tracking closeness and accumulated-score reward threshold.';
s=p.slides.getItem(5);
txt(s,'choice_heading','Two independently moving targets',584,190,624,85,32,C.blue,true);
txt(s,'choice_intro','At any moment, the animal can',584,282,624,48,28);
txt(s,'stay','Keep tracking',584,356,624,54,34,C.orange,true);
txt(s,'switch','Switch to the other target',584,430,624,54,34,C.orange,true);
txt(s,'disengage','Disengage',584,504,624,54,34,C.orange,true);
txt(s,'choice_readout','Gaze provides a continuous readout of choice.',584,594,624,70,26,C.gray,false);
s.speakerNotes.text='Tracking alone does not give us a choice, so we introduce an alternative. Two targets move independently. The animal can keep tracking the same target, switch to the other target, or disengage altogether. Choice unfolds continuously and is visible in the gaze trajectory.\n\nSources: opening.docx, paragraphs after [FROM HERE]; cosyne27.docx, paradigm description and Figure 1 caption. Existing embedded movie t2_rew, also in cops-task/demo/movies/t2_rew.mp4.';
s=p.slides.getItem(6);
txt(s,'hidden_value','Hidden spatial reward landscape',584,144,624,44,28,C.green,true);
await img(s,'landscape','assets/task_display.png',688,196,336,336);
txt(s,'map_caption','Landscape shown for illustration',584,544,624,34,22,C.gray,false,'center',true);
txt(s,'reward_rule','Reward rate = accuracy × spatial value',584,594,624,45,30,C.green,true);
txt(s,'learning','The animal learns where tracking is valuable.',584,645,624,58,26);
s.speakerNotes.text='Then we add value. Tracking is not equally rewarding everywhere. An initially unknown spatial reward landscape weights the tracking score, so tracking near its peak earns reward faster. As the two targets move through space, the value of tracking each target changes. The animal must track the targets while learning where tracking is valuable.\n\nThe map is a schematic for the audience and is not visible to the animal. The top-left peak matches the recEx rewardLandscape=1 demonstration. In implementation, spatial reward gain is evaluated at gaze position and multiplies tracking accuracy. Other experimental blocks can use different peak positions.\n\nSources: opening.docx and cosyne27.docx, Figure 1 caption. Artwork: cops_project/outupt/posters/cosyne27/f1_v3.ai, panel A. Embedded movie t2_land retained from the source deck. Mechanics: recEx.m, configureCoPsRecordingx.m and runTrialTaskCoPsx.m.';
s=p.slides.getItem(7);
txt(s,'uncertainty_summary','Dynamic noise and texture coherence control the available sensory evidence',72,132,1136,48,28);
const xs=[564,782,1000],labels=['Naturalistic texture','Isolated targets','Targets + noise'];
const files=['naturalistic_texture.png','isolated_targets.png','targets_in_noise.png'];
for(let i=0;i<3;i++){
 txt(s,'construction_label_'+i,labels[i],xs[i]-9,178,198,32,23,C.ink,true,'center');
 await img(s,'construction_'+i,'assets/'+files[i],xs[i],218,180,180);
}
txt(s,'coherence_heading','Texture coherence',564,442,624,42,30,C.blue,true);
for(let i=0;i<3;i++){
 await img(s,'coherence_'+i,`coherence_sources/coh_lvls_w1_horz_${i}.png`,xs[i]+12,496,156,156);
 txt(s,'coherence_level_'+i,['100%','75%','50%'][i],xs[i]+12,660,156,34,26,C.ink,false,'center');
}
s.speakerNotes.text='Finally, we add perceptual uncertainty. We generate targets from naturalistic textures and present them either in isolation or against dynamic background noise. We can also vary texture coherence, illustrated here by original 100%, 75%, and 50% coherence samples. Lower coherence reduces the naturalistic texture structure and changes the sensory evidence available for tracking. Vision, spatial value, and gaze behavior can now change continuously within the same task.\n\nTexture coherence and target visibility are distinct controls. Coherence mixes naturalistic-texture and phase-scrambled-noise texture statistics before synthesis. Visibility instead controls the alpha blend of the target with its background. The noisy embedded movie is an example of the complete task, rather than a demonstration of the three listed coherence levels.\n\nSources: opening.docx; cosyne27.docx, Figures 1 and 2 captions. Construction images: original embedded artwork from cops_project/outupt/posters/cosyne27/f1_v3.ai, panel B. Coherence samples: cops_project/outupt/posters/grc26/coh_lvls_w1_horz.pdf, original 100%, 75%, and 50% panels. Source movie t2_land_dynamic retained from the deck. Mechanics: +copsstim/generateCorey.m and makeStimulusCoPsx.m.';
await fs.writeFile(path.join(B,'edit_config.json'),JSON.stringify(config,null,2));
await fs.writeFile(path.join(B,'font_policy.json'),JSON.stringify(fontPolicy,null,2));
await fs.mkdir(path.join(B,'authored_renders'),{recursive:true});
for(let i=4;i<8;i++){
 const blob=await p.export({slide:p.slides.getItem(i),format:'png',scale:1});
 await fs.writeFile(path.join(B,'authored_renders',`slide-${i+1}.png`),new Uint8Array(await blob.arrayBuffer()));
}
await (await PresentationFile.exportPptx(p)).save(path.join(B,'authored.pptx'));
console.log('Authored slides 5–8 with Calibri source typography and source artwork.');
