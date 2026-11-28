import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {finalizePresentation} from 'file:///C:/Users/zajkowskiwk/.codex/plugins/cache/openai-primary-runtime/presentations/26.1112.11011/skills/presentations/container_tools/artifact_tool_utils.mjs';
process.env.RUNTIME_NODE_MODULES=String.raw`C:\Users\zajkowskiwk\.cache\codex-runtimes\codex-primary-runtime\dependencies\node\node_modules`;
const workspaceDir=String.raw`C:\Users\zajkowskiwk\Documents\cops-task`;
const B=path.join(workspaceDir,'artifacts/warsaw27/build');
const S=String.raw`C:\Users\zajkowskiwk\.codex\plugins\cache\openai-primary-runtime\presentations\26.1112.11011\skills\presentations`;
const referencePath=path.join(B,'Warsaw27_Opening_Slides_v2_original.pptx');
const result=await finalizePresentation({
 workspaceDir,candidatePath:path.join(B,'candidate.pptx'),finalPath:path.join(workspaceDir,'artifacts/warsaw27/output/Warsaw27_Opening_Slides_v2.pptx'),
 pythonExecutable:String.raw`C:\Users\zajkowskiwk\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe`,
 integrityValidatorPath:path.join(S,'container_tools/inspect_presentation_package_integrity.py'),
 layoutValidatorPath:path.join(S,'container_tools/inspect_presentation_layout_geometry.py'),
 layoutArgs:['--expected-slide-size-emu','12192000,6858000','--validate-bullet-geometry','--validate-heading-fit'],
 explicitTotalSlideCount:8,requiredNativeTableOwnerSlides:[],requiredNativeChartOwnerSlides:[],
 fontPolicy:{basis:'reference',families:['Calibri'],referencePath,referenceSha256:createHash('sha256').update(await fs.readFile(referencePath)).digest('hex')},
 verifyArtifactToolImport:true,receiptPath:path.join(B,'validation.json')
});
console.log(JSON.stringify(result));
