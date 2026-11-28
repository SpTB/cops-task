from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
from lxml import etree as E
import copy,json,posixpath,hashlib
B=Path(__file__).resolve().parent
NS={'p':'http://schemas.openxmlformats.org/presentationml/2006/main','a':'http://schemas.openxmlformats.org/drawingml/2006/main','r':'http://schemas.openxmlformats.org/officeDocument/2006/relationships'}
REL='http://schemas.openxmlformats.org/package/2006/relationships'; CT='http://schemas.openxmlformats.org/package/2006/content-types'
config=json.loads((B/'edit_config.json').read_text())
def xml(d):return E.fromstring(d)
def outxml(r):return E.tostring(r,xml_declaration=True,encoding='UTF-8',standalone=True)
def resolve(part,target):return target.lstrip('/') if target.startswith('/') else posixpath.normpath(posixpath.join(posixpath.dirname(part),target))
def rp(part):return posixpath.join(posixpath.dirname(part),'_rels',posixpath.basename(part)+'.rels')
with ZipFile(B/'source.pptx') as src,ZipFile(B/'authored.pptx') as authored:
 data={n:src.read(n) for n in src.namelist()};ct=xml(data['[Content_Types].xml'])
 act=xml(authored.read('[Content_Types].xml'));ctmap={x.get('PartName').lstrip('/'):x.get('ContentType') for x in act if E.QName(x).localname=='Override'}
 copied={};newtypes={}
 def copypart(part):
  if part in copied:return copied[part]
  dest=posixpath.join(posixpath.dirname(part),'w27t_'+posixpath.basename(part));copied[part]=dest
  data[dest]=authored.read(part)
  # Complete depth-axis labeling and flatten the overhead contour's geometry.
  # Both plots retain the same numerical Gaussian gain data.
  if part.endswith('.xml') and '/charts/' in part:
   cr=xml(data[dest]); cn={'c':'http://schemas.openxmlformats.org/drawingml/2006/chart','a':NS['a']}
   if cr.find('.//c:surfaceChart',cn) is not None or cr.find('.//c:surface3DChart',cn) is not None:
    cat=cr.find('.//c:catAx',cn); ser=cr.find('.//c:serAx',cn)
    if ser is not None:
     title=copy.deepcopy(cat.find('c:title',cn))
     for t in title.findall('.//a:t',cn):t.text='Vertical position (°)'
     ser.insert(list(ser).index(ser.find('c:axPos',cn))+1,title)
     skip=E.SubElement(ser,'{'+cn['c']+'}tickLblSkip');skip.set('val','16')
     tx=copy.deepcopy(cat.find('c:txPr',cn));ser.insert(list(ser).index(ser.find('c:crossAx',cn)),tx)
    if cr.find('.//c:surfaceChart',cn) is not None:
     view=cr.find('.//c:view3D',cn)
     hp=E.Element('{'+cn['c']+'}hPercent');hp.set('val','5');view.insert(2,hp)
    data[dest]=outxml(cr)
  if part in ctmap:newtypes[dest]=ctmap[part]
  if rp(part) in authored.namelist():
   rr=xml(authored.read(rp(part)))
   for rel in rr:
    if rel.get('TargetMode')=='External':continue
    to=copypart(resolve(part,rel.get('Target')))
    rel.set('Target',posixpath.relpath(to,posixpath.dirname(dest)))
   data[rp(dest)]=outxml(rr)
  return dest
 for n in range(5,9):
  part=f'ppt/slides/slide{n}.xml';relpart=rp(part)
  original=xml(data[part]);a=xml(authored.read(part));rels=xml(data[relpart]);armap={r.get('Id'):r for r in xml(authored.read(relpart))}
  tree=original.find('p:cSld/p:spTree',NS)
  for node in list(tree):
   tag=E.QName(node).localname
   if tag in ['nvGrpSpPr','grpSpPr']:continue
   if tag=='sp' and node.find('p:nvSpPr/p:nvPr/p:ph',NS) is not None:
    ts=node.findall('.//a:t',NS);ts[0].text=config[str(n)]['title']
    for t in ts[1:]:t.text=''
   elif tag=='pic' and node.find('p:nvPicPr/p:nvPr/a:videoFile',NS) is not None and config[str(n)]['movie']:
    frame=node.find('p:spPr/a:xfrm',NS);c=config[str(n)]['movie']
    for k,v in {'x':c['left'],'y':c['top']}.items():frame.find('a:off',NS).set(k,str(round(v*9525)))
    for k,v in {'cx':c['width'],'cy':c['height']}.items():frame.find('a:ext',NS).set(k,str(round(v*9525)))
   else:tree.remove(node)
  if not config[str(n)]['movie']:
   for timing in original.findall('p:timing',NS):original.remove(timing)
  nextid=max(map(int,tree.xpath('.//p:cNvPr/@id',namespaces=NS)))+1;count=0
  for sh in a.find('p:cSld/p:spTree',NS):
   tag=E.QName(sh).localname;name=sh.xpath('.//p:cNvPr/@name',namespaces=NS)
   if not ((tag=='sp' and name and name[0].startswith('W27T_')) or tag=='graphicFrame' or(tag=='pic'and name==[''])):continue
   item=copy.deepcopy(sh);count+=1
   for nv in item.xpath('.//p:cNvPr',namespaces=NS):
    nv.set('id',str(nextid));nextid+=1
    if not nv.get('name'):nv.set('name',f'W27T_illustration_{count}')
   relindex=0
   for el in item.iter():
    for att,val in list(el.attrib.items()):
     if not att.startswith('{'+NS['r']+'}'):continue
     rel=armap[val];target=copypart(resolve(part,rel.get('Target')));relindex+=1;rid=f'rIdW27T_{count}_{relindex}'
     E.SubElement(rels,'{'+REL+'}Relationship',Id=rid,Type=rel.get('Type'),Target=posixpath.relpath(target,posixpath.dirname(part)))
     el.set(att,rid)
   tree.append(item)
  note=f'ppt/notesSlides/notesSlide{n}.xml';data[note]=authored.read(note)
  noterels=E.Element('{'+REL+'}Relationships',nsmap={None:REL})
  E.SubElement(noterels,'{'+REL+'}Relationship',Id='rId1',Type=NS['r']+'/notesMaster',Target='../notesMasters/notesMaster1.xml')
  E.SubElement(noterels,'{'+REL+'}Relationship',Id='rId2',Type=NS['r']+'/slide',Target=f'../slides/slide{n}.xml')
  data[rp(note)]=outxml(noterels)
  if not any(r.get('Type').endswith('/notesSlide') for r in rels):E.SubElement(rels,'{'+REL+'}Relationship',Id='rIdW27T_notes',Type=NS['r']+'/notesSlide',Target=f'../notesSlides/notesSlide{n}.xml')
  newtypes[note]='application/vnd.openxmlformats-officedocument.presentationml.notesSlide+xml'
  data[part]=outxml(original);data[relpart]=outxml(rels)
 for part,typ in newtypes.items():
  found=next((c for c in ct if c.get('PartName')=='/'+part),None)
  if found is None:E.SubElement(ct,'{'+CT+'}Override',PartName='/'+part,ContentType=typ)
  else:found.set('ContentType',typ)
 data['[Content_Types].xml']=outxml(ct)
 with ZipFile(B/'candidate.pptx','w',ZIP_DEFLATED) as z:
  for k,v in data.items():z.writestr(k,v)
 changed=[n for n in src.namelist() if src.read(n)!=data[n]]
 for n in range(1,5):assert src.read(f'ppt/slides/slide{n}.xml')==data[f'ppt/slides/slide{n}.xml']
 for n in src.namelist():
  if n.endswith('.mp4'):assert src.read(n)==data[n]
 (B/'preservation.json').write_text(json.dumps({'changed_original_parts':changed,'new_parts':len(data)-len(src.namelist()),'source_sha256':hashlib.sha256((B/'source.pptx').read_bytes()).hexdigest()},indent=2))
 print('Built candidate with native charts, original template and retained movies.')
