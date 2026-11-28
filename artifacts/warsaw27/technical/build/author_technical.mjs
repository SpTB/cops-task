import fs from 'node:fs/promises';
import path from 'node:path';
import {FileBlob,PresentationFile} from 'file:///C:/Users/zajkowskiwk/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/@oai/artifact-tool/dist/artifact_tool.mjs';
const B=String.raw`C:\Users\zajkowskiwk\Documents\cops-task\artifacts\warsaw27\technical\build`;
const old=path.resolve(B,'../../build');
const p=await PresentationFile.importPptx(await FileBlob.load(path.join(B,'source.pptx')));
const C={ink:'#1E2833',blue:'#3B74AE',green:'#2D9D5C',orange:'#D86627',gray:'#8795A6',grid:'#E5E9ED'};
const config={
 5:{title:'Continuous tracking and reward',movie:{left:72,top:178,width:360,height:360}},
 6:{title:'Continuous choice between two targets',movie:{left:72,top:178,width:360,height:360}},
 7:{title:'A spatial reward landscape',movie:null},
 8:{title:'Controlling perceptual uncertainty',movie:{left:72,top:214,width:384,height:384}}
};
function txt(s,name,text,x,y,w,h,size=28,color=C.ink,bold=false,align='left',italic=false){
 const t=s.shapes.add({geometry:'textbox',name:'W27T_'+name,position:{left:x,top:y,width:w,height:h},fill:'none',line:{fill:'none',width:0}});
 t.text=text;t.text.style={fontSize:size,typeface:'Calibri',color,bold,italic,alignment:align,verticalAlignment:'top',autoFit:'none',wrap:'square',insets:0};
 return t;
}
async function img(s,name,file,x,y,w,h){
 return s.images.add({blob:new Uint8Array(await fs.readFile(file)),contentType:'image/png',alt:'W27T_'+name,position:{left:x,top:y,width:w,height:h},fit:'contain'});
}
function chart(s,type,cfg){
 function normalize(o){for(const[k,v]of Object.entries(o)){if(v&&typeof v==='object'){if(/^(line|stroke|majorGridlines|minorGridlines)$/.test(k)&&!v.style)v.style='solid';normalize(v);}}}
 normalize(cfg);return s.charts.add(type,cfg);
}
for(let n=5;n<=8;n++){
 const s=p.slides.getItem(n-1),c=config[n];
 for(const sh of [...s.shapes.items]){if(sh.name==='Title 1')sh.text=c.title;else sh.delete();}
 const movie=s.images.items.find(im=>['t1_rew','t2_rew','t2_land','t2_land_dynamic'].includes(im.name));
 for(const im of [...s.images.items])if(im!==movie||!c.movie)im.delete();
 if(c.movie)movie.frame=c.movie;
}
// A normalized mechanistic example, deliberately labeled schematic.
let s=p.slides.getItem(4);
txt(s,'accuracy','Accuracy aₖ = max(0, 1 − dₖ / R)',492,152,716,44,28,C.blue,true);
txt(s,'accumulation','Aₖ₊₁ = Aₖ + aₖ',492,198,716,44,28,C.green,true);
const pairs=[[0,0],[1,.2],[2,.6],[3,1.01],[3,0],[4,.25],[5,.5],[6,.5],[7,.74],[8,1.01],[8,0],[9,.45],[10,1.01],[10,0],[11,.15],[12,.4],[13,.7],[14,1.01],[14,0],[15,.3],[16,.6],[17,1.01],[17,0],[18,.35],[19,.7],[20,.9]];
const rewardTimes=[3,8,10,14,17];
const tickX=[],tickY=[];for(const t of rewardTimes){tickX.push(t,t,null);tickY.push(1.075,1.16,null);}
const tickStyle={typeface:'Calibri',fontSize:18,fill:C.ink};
chart(s,'scatter',{
 name:'W27T_accumulation_chart',position:{left:480,top:247,width:724,height:328},
 series:[
  {name:'Accumulation',xValues:pairs.map(q=>q[0]),values:pairs.map(q=>q[1]),smooth:false,line:{fill:C.green,width:3},marker:{symbol:'none'}},
  {name:'Threshold H',xValues:[0,20],values:[1,1],smooth:false,line:{fill:C.gray,width:1.6,style:'dashed'},marker:{symbol:'none'}},
  {name:'Reward',xValues:rewardTimes,values:rewardTimes.map(()=>1.12),smooth:false,line:{fill:'none',width:0},marker:{symbol:'circle',size:6,fill:C.orange}}
 ],scatterOptions:{style:'lineWithMarkers'},hasLegend:true,legend:{position:'top',textStyle:{typeface:'Calibri',fontSize:18}},
 xAxis:{min:0,max:20,majorUnit:5,title:{text:'Time (s)',textStyle:{typeface:'Calibri',fontSize:20}},textStyle:tickStyle,line:{fill:C.gray,width:1},majorGridlines:null},
 yAxis:{min:0,max:1.2,majorUnit:.5,numberFormatCode:'0.0',title:{text:'Accumulated score A / H',textStyle:{typeface:'Calibri',fontSize:20}},textStyle:tickStyle,line:{fill:C.gray,width:1},majorGridlines:{fill:C.grid,width:1}},
 chartFill:'none',plotAreaFill:'none',chartLine:{fill:'none'},plotAreaLine:{fill:'none'}
});
txt(s,'schematic','Schematic accumulator, normalized by threshold H',492,578,716,28,18,C.gray,false,'left',true);
txt(s,'threshold_rule','A > H delivers reward and resets A to zero.\nTracking continues after each reward.',492,615,716,75,26);
txt(s,'protocol','Protocol: approximately 20-s trials\nMotion: bounded random walk, variable speed\nTarget position updates: 30 Hz\nDisplay: 24.8° × 24.8°\nR: tracking accuracy radius\nMovie: 10-s demonstration',72,550,370,152,19,C.gray);
s.speakerNotes.text='A single naturalistic texture target moves continuously and the animal follows it with gaze. At eye sample k, d_k is gaze-to-target distance and R is the accuracy radius. Accuracy is max(0,1-d_k/R). In the flat-value condition the shared score accumulator increases by accuracy at each valid eye sample. A reward occurs when A>H and a reward pulse is not already active. The accumulator resets to zero at an accepted delivery; the implementation discards the overshoot. Tracking does not stop at reward.\n\nThe green sawtooth and orange reward marks are a mechanistic schematic, not experimental measurements. It uses the Figure 1C visual logic while isolating the single-target construction step. Time and event spacing are illustrative; accumulation is normalized by H. Flat segments correspond to zero accuracy.\n\nProtocol labels (approximately 20-second trials, position updates at30Hz, 24.8-degree display) follow cosyne27/f1_v3.ai. The embedded demonstration movie is10s. Main targets follow a bounded random walk, so speed varies; the12deg/s pursuit-dot parameter describes a separate block.\n\nSources: opening.docx after [FROM HERE]; cosyne27.docx and cops_project/outupt/posters/cosyne27/f1_v3.ai, panelsA,C; calc_closeness.m; runTrialTaskCoPsx.m1080-1160. Original t1_rew movie retained.';
s=p.slides.getItem(5);
txt(s,'choice_intro','Two independent trajectories, one shared accumulator',492,146,716,45,28,C.blue,true);
txt(s,'nearest_accuracy','aₖ = maxᵢ [1 − ‖gₖ − xᵢ,ₖ‖ / R]₊',492,192,716,46,28);
await img(s,'empirical_x',path.join(B,'assets','trial71_x.png'),492,282,334,265);
await img(s,'empirical_y',path.join(B,'assets','trial71_y.png'),862,282,334,265);
txt(s,'target1_legend','Target 1',514,248,160,32,21,'#0073BD',true);
txt(s,'target2_legend','Target 2',700,248,160,32,21,'#D9541A',true);
txt(s,'gaze_legend','Gaze',886,248,140,32,21,'#000000',true);
txt(s,'trace_time','Dotted: reward delivery. Dashed: reward-peak coordinates.',492,548,716,30,19,C.gray,false,'center');
txt(s,'choices','Continue tracking, switch targets, or disengage',492,587,716,46,28,C.orange,true);
txt(s,'state_readout','Gaze trajectories reveal when each transition occurs.',492,635,716,50,26);
txt(s,'motion_details','Two independent bounded random walks\nPosition updates every 33.3 ms\nNo fixed target speed in degrees per second\nChoice can change within a trial',72,558,370,125,19,C.gray);
s.speakerNotes.text='We add a second independently moving target. The nearer target determines momentary tracking accuracy; the default configuration uses a single shared reward accumulator. This avoids defining choices as isolated button presses. The animal can maintain tracking, switch between targets, or enter a non-tracking state.\n\nThe X/Y position timecourses are real two-target experimental data from Lychee trial71, also used in the Cosyne Figure1C source. Target1 and Target2 traces show independent target motion; the gaze trace is the continuous behavioral readout.\n\nSources: cops_project/outupt/posters/cosyne27/traj/ly_track_t71.pdf, generated by cops-analysis/poster_plot_traj_script.m; session Lychee2026-08-11 ly_14.16.t125_540-by-30Hz_steps_gs2.25_noiseMixNull-1-1-1-1-1, trial71. Formula: calc_closeness.m and runTrialTaskCoPsx.m1080-1088. Movie t2_rew retained.';
// Identical analytical gain field shown as a contour map and a native surface.
s=p.slides.getItem(6);
txt(s,'spatial_rule','Aₖ₊₁ = Aₖ + aₖ V(gₖ)',72,141,1136,45,30,C.green,true);
txt(s,'map_heading','Screen coordinates',72,203,460,40,28,C.blue,true);
txt(s,'surface_heading','Height represents spatial reward gain',600,203,608,40,28,C.green,true);
const N=65, coords=Array.from({length:N},(_,i)=>-12.4+i*24.8/(N-1));
const series=coords.map(y=>({name:y.toFixed(1),values:coords.map(x=>1+1.25*Math.exp(-((x+6.2)**2+(y-6.2)**2)/(2*3.5**2)))}));
const bands=['#534268','#426B84','#31968F','#8DBF80','#F0DF7A'];
const common={categories:coords.map(x=>x.toFixed(1)),series,hasLegend:false,
 surface:{wireframe:false,bandFormats:bands.map((color,index)=>({index,fill:color,stroke:{fill:'none'}})),floor:{fill:'none',stroke:{fill:'none'}},sideWall:{fill:'none',stroke:{fill:'none'}},backWall:{fill:'none',stroke:{fill:'none'}}},
 chartFill:'none',plotAreaFill:'none',chartLine:{fill:'none'},plotAreaLine:{fill:'none'},
 xAxis:{title:{text:'Horizontal position (°)',textStyle:{typeface:'Calibri',fontSize:20}},textStyle:{typeface:'Calibri',fontSize:16,fill:C.ink},tickLabelInterval:16,line:{fill:C.gray,width:1},majorGridlines:null},
 yAxis:{min:1,max:2.25,majorUnit:.25,title:{text:'Spatial reward gain',textStyle:{typeface:'Calibri',fontSize:20}},textStyle:{typeface:'Calibri',fontSize:16,fill:C.ink},line:{fill:C.gray,width:1},majorGridlines:{fill:C.grid,width:1}}
};
chart(s,'surface',{...common,name:'W27T_gain_contour',position:{left:60,top:252,width:488,height:340},view3d:{rotX:90,rotY:0,perspective:0,rightAngleAxes:false},yAxis:{...common.yAxis,title:'',tickLabelPosition:'none',line:{fill:'none'},majorGridlines:null}});
chart(s,'surface3D',{...common,name:'W27T_gain_surface',position:{left:582,top:250,width:626,height:355},view3d:{rotX:25,rotY:35,perspective:15,rightAngleAxes:false}});
txt(s,'map_gain','Color shows spatial reward gain (1× to 2.25×)',72,588,480,30,20,C.gray);
txt(s,'landscape_formula','V(g) = 1 + (M − 1) exp[−‖g − μ‖² / (2σ²)]',72,626,1136,48,28);
txt(s,'landscape_details','Example: M = 2.25×, σ = 3.5°, peak μ = (−6.2°, +6.2°). The animal never sees this map.',72,677,1136,30,19,C.gray);
s.speakerNotes.text='We introduce a hidden spatial reward landscape. The score increment is tracking accuracy multiplied by the spatial gain evaluated at gaze position g_k. Both views show exactly the same analytical Gaussian field, with baseline gain1 and peak gain M=2.25. Sigma is3.5degrees and the example peak is in the upper-left quadrant at(-6.2,+6.2)degrees on a24.8-degree display. The2D view preserves screen location; the3D view makes the gain magnitude explicit. Height is a reward multiplier, not a physical surface and not the probability of reward. The surface is hidden from the animal, which must learn it through reward.\n\nThe field is a sampled analytical representation of the task function. Code normalizes the Gaussian by the sampled maximum; the grid here includes the peak exactly. Sources: gauss_rew_land.m13-23; setDefaultsCoPs.m71,173-185; runTrialTaskCoPsx.m1103-1120. Cosyne Figure1A labels the24.8-degree display and3.5-degree SD. The source deck simpler schematic is replaced by these clean native charts.';
s=p.slides.getItem(7);
txt(s,'uncertainty_summary','Dynamic background noise and texture statistics provide separate sensory manipulations',72,132,1136,48,27);
const xs=[516,750,984],labels=['Naturalistic texture','Isolated targets','Targets + noise'];
for(let i=0;i<3;i++){
 txt(s,'construction_label_'+i,labels[i],xs[i]-6,180,198,32,23,C.ink,true,'center');
 await img(s,'construction_'+i,path.join(old,'assets',['naturalistic_texture.png','isolated_targets.png','targets_in_noise.png'][i]),xs[i],222,184,184);
}
txt(s,'coherence_heading','Texture coherence',516,438,684,42,30,C.blue,true);
for(let i=0;i<3;i++){
 await img(s,'coherence_'+i,path.join(old,'coherence_sources',`coh_lvls_w1_horz_${i}.png`),xs[i]+14,488,156,156);
 txt(s,'coherence_level_'+i,['100%','75%','50%'][i],xs[i]+14,650,156,34,26,C.ink,false,'center');
}
txt(s,'uncertainty_detail','Coherence mixes naturalistic and phase-\nscrambled noise texture statistics.\nTarget visibility controls alpha blending\nwith the background independently.',72,619,402,85,18,C.gray);
s.speakerNotes.text='Targets are generated from naturalistic textures and can be presented in isolation or against dynamic background noise. Texture coherence mixes naturalistic texture statistics with phase-scrambled-noise texture statistics before synthesis. The100%,75%,50% panels are actual source examples. Target visibility is a separate alpha-blending manipulation and should not be conflated with coherence. The embedded movie illustrates the complete noisy task and does not enumerate the three coherence levels shown.\n\nSources: Cosyne f1_v3.ai panelB for the construction images; cops_project/outupt/posters/grc26/coh_lvls_w1_horz.pdf for coherence examples; +copsstim/generateCorey.m254-263,298-300 and makeStimulusCoPsx.m315-318,989-1018. Original t2_land_dynamic movie retained.';
await fs.writeFile(path.join(B,'edit_config.json'),JSON.stringify(config,null,2));
await fs.writeFile(path.join(B,'landscape_data.json'),JSON.stringify({coordinates:coords,series,mu:[-6.2,6.2],sigma:3.5,peakGain:2.25},null,2));
await fs.mkdir(path.join(B,'authored_renders'),{recursive:true});
for(let i=4;i<8;i++){
 const b=await p.export({slide:p.slides.getItem(i),format:'png',scale:1});
 await fs.writeFile(path.join(B,'authored_renders',`slide-${i+1}.png`),new Uint8Array(await b.arrayBuffer()));
}
await (await PresentationFile.exportPptx(p)).save(path.join(B,'authored.pptx'));
console.log('Authored technical revision.');
