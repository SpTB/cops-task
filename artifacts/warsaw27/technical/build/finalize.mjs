import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {finalizePresentation} from 'file:///C:/Users/zajkowskiwk/.codex/plugins/cache/openai-primary-runtime/presentations/26.1112.11011/skills/presentations/container_tools/artifact_tool_utils.mjs';
process.env.RUNTIME_NODE_MODULES=String.raw`C:\Users\zajkowskiwk\.cache\codex-runtimes\codex-primary-runtime\dependencies\node\node_modules`;
process.on('uncaughtException',e=>{console.error(e);process.exit(1);});
process.on('unhandledRejection',e=>{console.error(e);process.exit(1);});
const W=String.raw`C:\Users\zajkowskiwk\Documents\cops-task`,B=path.join(W,'artifacts/warsaw27/technical/build');
const S=String.raw`C:\Users\zajkowskiwk\.codex\plugins\cache\openai-primary-runtime\presentations\26.1112.11011\skills\presentations`;
const referencePath=path.join(B,'source.pptx');
const result=await finalizePresentation({workspaceDir:W,candidatePath:path.join(B,'candidate_reviewed.pptx'),finalPath:path.join(B,'../output/Warsaw27_Opening_Slides_v3_technical_reviewed.pptx'),
 pythonExecutable:String.raw`C:\Users\zajkowskiwk\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe`,
 integrityValidatorPath:path.join(S,'container_tools/inspect_presentation_package_integrity.py'),layoutValidatorPath:path.join(S,'container_tools/inspect_presentation_layout_geometry.py'),
 layoutArgs:['--expected-slide-size-emu','12192000,6858000','--validate-bullet-geometry','--validate-heading-fit'],explicitTotalSlideCount:8,
 requiredNativeTableOwnerSlides:[],requiredNativeChartOwnerSlides:[5,7],requiredEmbeddedWorkbookChartOwnerSlides:[5,7],materializeLiteralChartWorkbooks:true,nativeChartTargetApplication:'powerpoint',
 fontPolicy:{basis:'reference',families:['Calibri'],referencePath,referenceSha256:createHash('sha256').update(await fs.readFile(referencePath)).digest('hex')},verifyArtifactToolImport:true,receiptPath:path.join(B,'reviewed_validation.json')});
console.log(JSON.stringify({finalPath:result.finalPath,finalSha256:result.finalSha256,package:result.packageIntegrity,layout:result.presentationLayout,charts:result.nativeChartValidation}));
process.exit(0);
