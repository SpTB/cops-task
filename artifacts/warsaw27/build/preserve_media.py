from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
from lxml import etree as E
import copy, json, posixpath, hashlib

B=Path(__file__).resolve().parent
NS={'p':'http://schemas.openxmlformats.org/presentationml/2006/main','a':'http://schemas.openxmlformats.org/drawingml/2006/main','r':'http://schemas.openxmlformats.org/officeDocument/2006/relationships'}
REL='http://schemas.openxmlformats.org/package/2006/relationships'
CT='http://schemas.openxmlformats.org/package/2006/content-types'
config=json.loads((B/'edit_config.json').read_text())
def xml(data): return E.fromstring(data)
def serialize(root): return E.tostring(root,xml_declaration=True,encoding='UTF-8',standalone=True)
def resolve(part,target):
 return target.lstrip('/') if target.startswith('/') else posixpath.normpath(posixpath.join(posixpath.dirname(part),target))

with ZipFile(B/'Warsaw27_Opening_Slides_v2_original.pptx') as src,ZipFile(B/'authored.pptx') as authored:
 data={i.filename:src.read(i.filename) for i in src.infolist()}
 ct=xml(data['[Content_Types].xml'])
 for n in range(5,9):
  part=f'ppt/slides/slide{n}.xml'; relpart=f'ppt/slides/_rels/slide{n}.xml.rels'
  original=xml(data[part]); root=xml(authored.read(part)); rels=xml(data[relpart]); ar=xml(authored.read(relpart))
  armap={r.get('Id'):r for r in ar}
  tree=original.find('p:cSld/p:spTree',NS)
  # Retain the original movie shape, its IDs, relationships, and all playback timing.
  for sh in list(tree.findall('p:sp',NS)):
   if sh.find('p:nvSpPr/p:nvPr/p:ph',NS) is not None:
    sh.find('.//a:t',NS).text=config[str(n)]['title']
   else:tree.remove(sh)
  pic=tree.find('p:pic',NS); frame=pic.find('p:spPr/a:xfrm',NS)
  # PowerPoint emits an empty optional relationship on the media action. Keep
  # the action, but omit the empty ID so the package contains no dangling refs.
  for link in pic.findall('.//a:hlinkClick',NS):
   if link.get('{'+NS['r']+'}id')=='':del link.attrib['{'+NS['r']+'}id']
  c=config[str(n)]['movie']
  for key,val in {'x':c['left'],'y':c['top']}.items():frame.find('a:off',NS).set(key,str(round(val*9525)))
  for key,val in {'cx':c['width'],'cy':c['height']}.items():frame.find('a:ext',NS).set(key,str(round(val*9525)))
  nextid=max(int(v) for v in tree.xpath('.//p:cNvPr/@id',namespaces=NS))+1
  count=0
  for sh in root.find('p:cSld/p:spTree',NS):
   tag=E.QName(sh).localname
   name=sh.xpath('.//p:cNvPr/@name',namespaces=NS)
   take=(tag=='sp' and name and name[0].startswith('W27_')) or (tag=='pic' and name==[''])
   if not take:continue
   item=copy.deepcopy(sh); count+=1
   for nv in item.xpath('.//p:cNvPr',namespaces=NS):
    nv.set('id',str(nextid));nextid+=1
    if not nv.get('name'):nv.set('name',f'W27_source_illustration_{count}')
   for element in item.iter():
    for att,val in list(element.attrib.items()):
     if not att.startswith('{'+NS['r']+'}'):continue
     rel=armap[val]; target=resolve(part,rel.get('Target'))
     assert rel.get('Type').endswith('/image'),target
     newtarget='ppt/media/w27_'+posixpath.basename(target)
     data[newtarget]=authored.read(target)
     rid=f'rIdW27_{count}'
     E.SubElement(rels,'{'+REL+'}Relationship',Id=rid,Type=rel.get('Type'),Target='../media/'+posixpath.basename(newtarget))
     element.set(att,rid)
   tree.append(item)
  # New notes use the deck's original notes master.
  note=f'ppt/notesSlides/notesSlide{n}.xml'
  data[note]=authored.read(note)
  noterels=E.Element('{'+REL+'}Relationships',nsmap={None:REL})
  E.SubElement(noterels,'{'+REL+'}Relationship',Id='rId1',Type=NS['r']+'/notesMaster',Target='../notesMasters/notesMaster1.xml')
  E.SubElement(noterels,'{'+REL+'}Relationship',Id='rId2',Type=NS['r']+'/slide',Target=f'../slides/slide{n}.xml')
  data[f'ppt/notesSlides/_rels/notesSlide{n}.xml.rels']=serialize(noterels)
  E.SubElement(rels,'{'+REL+'}Relationship',Id='rIdW27_notes',Type=NS['r']+'/notesSlide',Target=f'../notesSlides/notesSlide{n}.xml')
  E.SubElement(ct,'{'+CT+'}Override',PartName='/'+note,ContentType='application/vnd.openxmlformats-officedocument.presentationml.notesSlide+xml')
  data[part]=serialize(original);data[relpart]=serialize(rels)
 data['[Content_Types].xml']=serialize(ct)
 dest=B/'candidate.pptx'
 with ZipFile(dest,'w',ZIP_DEFLATED) as out:
  for name,payload in data.items():out.writestr(name,payload)
 # Verify every original part other than the four slide XMLs/rels and content types is byte-identical.
 allowed={'[Content_Types].xml'}|{f'ppt/slides/slide{n}.xml' for n in range(5,9)}|{f'ppt/slides/_rels/slide{n}.xml.rels' for n in range(5,9)}
 changed=[name for name in src.namelist() if src.read(name)!=data[name]]
 assert set(changed)<=allowed,changed
 media=[name for name in src.namelist() if name.endswith('.mp4')]
 for name in media:assert data[name]==src.read(name)
 report={'changed_original_parts':changed,'original_movies_preserved':media,'unmodified_original_parts':len(src.namelist())-len(changed),'new_parts':len(data)-len(src.namelist()),'original_sha256':hashlib.sha256((B/'Warsaw27_Opening_Slides_v2_original.pptx').read_bytes()).hexdigest()}
 (B/'preservation_report.json').write_text(json.dumps(report,indent=2))
 print(json.dumps(report,indent=2))
