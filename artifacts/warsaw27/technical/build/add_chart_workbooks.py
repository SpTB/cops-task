"""Embed editable XLSX chart data, using only existing complete chart literals.

Usage: bundled-python add_chart_workbooks.py [candidate.pptx] [output.pptx]
The source package is never changed. Existing chart styles and caches remain.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import posixpath
from zipfile import ZipFile, ZIP_DEFLATED

from lxml import etree as E
from openpyxl import Workbook, load_workbook
from openpyxl.styles import Font
from openpyxl.utils import get_column_letter

C = 'http://schemas.openxmlformats.org/drawingml/2006/chart'
R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
P = 'http://schemas.openxmlformats.org/package/2006/relationships'
CT = 'http://schemas.openxmlformats.org/package/2006/content-types'
S = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'
NS = {'c': C}
SHEET = 'ChartData'


def q(local):
    return '{' + C + '}' + local


def encode(root):
    return E.tostring(root, encoding='UTF-8', xml_declaration=True, standalone=True)


def literals(container):
    """Return the original literal and its complete indexed text values."""
    candidates = [x for x in container if E.QName(x).localname in ('numLit', 'strLit')]
    if len(candidates) != 1:
        raise ValueError('Expected one unreferenced numLit/strLit data source')
    node = candidates[0]
    count = int(node.find(q('ptCount')).get('val'))
    points = node.findall(q('pt'))
    indices = [int(p.get('idx')) for p in points]
    if sorted(indices) != list(range(count)) or len(set(indices)) != count:
        raise ValueError('Incomplete or duplicate literal point indices')
    mapping = {int(p.get('idx')): p.find(q('v')).text for p in points}
    values = [mapping[i] for i in range(count)]
    if any(v is None for v in values):
        raise ValueError('Blank literal values cannot be materialized')
    return node, values


def make_ref(container, literal, formula):
    kind = E.QName(literal).localname
    ref = E.Element(q('numRef' if kind == 'numLit' else 'strRef'))
    E.SubElement(ref, q('f')).text = formula
    cache = deepcopy(literal)
    cache.tag = q('numCache' if kind == 'numLit' else 'strCache')
    ref.append(cache)
    container.replace(literal, ref)


def make_name_ref(series, address, label):
    tx = series.find(q('tx'))
    if tx is None:
        raise ValueError('Missing explicit series title')
    for child in list(tx):
        tx.remove(child)
    ref = E.SubElement(tx, q('strRef'))
    E.SubElement(ref, q('f')).text = f'{SHEET}!${address[0]}${address[1]}'
    cache = E.SubElement(ref, q('strCache'))
    E.SubElement(cache, q('ptCount'), val='1')
    point = E.SubElement(cache, q('pt'), idx='0')
    E.SubElement(point, q('v')).text = label


def workbook_for_chart(root):
    wb = Workbook()
    ws = wb.active
    ws.title = SHEET
    numeric_text = {}  # Preserve source numerical lexical values in XLSX XML.
    references = []
    series = root.findall('.//c:ser', NS)
    if not series:
        raise ValueError('Chart contains no data series')
    surface = root.find('.//c:surfaceChart', NS) is not None or root.find('.//c:surface3DChart', NS) is not None

    def write_vector(container, col, start_row=2):
        literal, vals = literals(container)
        numeric = E.QName(literal).localname == 'numLit'
        for j, text in enumerate(vals):
            cell = ws.cell(start_row + j, col)
            if numeric:
                # This only converts an existing literal, never invents values.
                cell.value = float(text)
                numeric_text[cell.coordinate] = text
                fmt = literal.find(q('formatCode'))
                if fmt is not None and fmt.text:
                    cell.number_format = fmt.text
            else:
                cell.value = text
        letter = get_column_letter(col)
        formula = f'{SHEET}!${letter}${start_row}:${letter}${start_row+len(vals)-1}'
        make_ref(container, literal, formula)
        references.append((formula, vals, numeric))
        return vals

    if surface:
        first_cat = series[0].find(q('cat'))
        _, categories = literals(first_cat)
        for ser in series:
            _, other = literals(ser.find(q('cat')))
            if other != categories:
                raise ValueError('Surface categories differ between series')
        # Standard editable surface matrix: shared category column, one column per series.
        for i, ser in enumerate(series):
            title_node = ser.find('c:tx/c:v', NS)
            if title_node is None or title_node.text is None:
                raise ValueError('Expected a literal surface series title')
            col = i + 2
            label = title_node.text
            ws.cell(1, col, label)
            make_name_ref(ser, (get_column_letter(col), 1), label)
            references.append((f'{SHEET}!${get_column_letter(col)}$1', [label], False))
            if i == 0:
                write_vector(ser.find(q('cat')), 1)
            else:
                literal, vals = literals(ser.find(q('cat')))
                formula = f'{SHEET}!$A$2:$A${len(vals)+1}'
                make_ref(ser.find(q('cat')), literal, formula)
                references.append((formula, vals, E.QName(literal).localname == 'numLit'))
            values = write_vector(ser.find(q('val')), col)
            if len(values) != len(categories):
                raise ValueError('Surface value/category lengths do not match')
        ws.freeze_panes = 'B2'
    else:
        # Scatter series may have unequal lengths and duplicate X values.
        for i, ser in enumerate(series):
            title_node = ser.find('c:tx/c:v', NS)
            if title_node is None or title_node.text is None:
                raise ValueError('Expected a literal scatter series title')
            label = title_node.text
            xcol, ycol = 2*i+1, 2*i+2
            # All headers derive from the chart title or the existing axis title.
            x_labels = root.xpath('.//c:valAx[c:axPos[@val="b"]]/c:title/c:tx/c:rich', namespaces=NS)
            axis_text = ''.join(x_labels[0].itertext()) if x_labels else 'X'
            ws.cell(1, xcol, axis_text)
            ws.cell(1, ycol, label)
            make_name_ref(ser, (get_column_letter(ycol), 1), label)
            references.append((f'{SHEET}!${get_column_letter(ycol)}$1', [label], False))
            xv = write_vector(ser.find(q('xVal')), xcol)
            yv = write_vector(ser.find(q('yVal')), ycol)
            if len(xv) != len(yv):
                raise ValueError('Scatter X/Y lengths do not match')
        ws.freeze_panes = 'A2'

    for cell in ws[1]:
        cell.font = Font(name='Calibri', bold=True)
    for col in ws.columns:
        ws.column_dimensions[col[0].column_letter].width = 18
    buf = BytesIO()
    wb.save(buf)
    # openpyxl emits 16-digit float strings. Preserve the original cache strings
    # exactly in the workbook to avoid introducing any rounding difference.
    patched = BytesIO()
    with ZipFile(BytesIO(buf.getvalue())) as source, ZipFile(patched, 'w', ZIP_DEFLATED) as target:
        for info in source.infolist():
            payload = source.read(info.filename)
            if info.filename == 'xl/worksheets/sheet1.xml':
                sheet_root = E.fromstring(payload)
                for cell in sheet_root.findall('.//{' + S + '}c'):
                    if cell.get('r') in numeric_text:
                        cell.find('{' + S + '}v').text = numeric_text[cell.get('r')]
                payload = encode(sheet_root)
            target.writestr(info, payload)
    return patched.getvalue(), references


def verify_workbook(blob, references):
    """Check every cached point against its embedded workbook cell."""
    wb = load_workbook(BytesIO(blob), data_only=False)
    ws = wb[SHEET]
    checked = 0
    with ZipFile(BytesIO(blob)) as z:
        sheet_root = E.fromstring(z.read('xl/worksheets/sheet1.xml'))
    raw_numbers = {c.get('r'): c.find('{' + S + '}v').text for c in sheet_root.findall('.//{' + S + '}c') if c.get('t') == 'n' and c.find('{' + S + '}v') is not None}
    for formula, values, numeric in references:
        region = formula.split('!', 1)[1].replace('$', '')
        if ':' in region:
            cells = [c for row in ws[region] for c in row]
        else:
            cells = [ws[region]]
        assert len(cells) == len(values), (formula, len(cells), len(values))
        for cell, text in zip(cells, values):
            if numeric:
                assert raw_numbers[cell.coordinate] == text, (formula, cell.coordinate)
                assert cell.value == float(text), (formula, cell.coordinate)
            else:
                assert str(cell.value) == text, (formula, cell.coordinate)
            checked += 1
    return checked


def main():
    here = Path(__file__).resolve().parent
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', nargs='?', type=Path, default=here/'candidate.pptx')
    parser.add_argument('output', nargs='?', type=Path, default=here/'candidate_with_workbooks.pptx')
    args = parser.parse_args()
    if args.source.resolve() == args.output.resolve():
        raise ValueError('The input and output must be different files')
    original_hash = sha256(args.source.read_bytes()).hexdigest()
    with ZipFile(args.source) as z:
        original = {i.filename: z.read(i.filename) for i in z.infolist()}
        infos = {i.filename: i for i in z.infolist()}
    data = original.copy()
    content = E.fromstring(data['[Content_Types].xml'])
    has_xlsx_type = any(x.get('Extension') == 'xlsx' for x in content)
    if not has_xlsx_type:
        E.SubElement(content, '{'+CT+'}Default', Extension='xlsx', ContentType='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
    reports = []
    chart_parts = [n for n in original if '/charts/' in n and n.endswith('.xml') and '/_rels/' not in n]
    for part in chart_parts:
        root = E.fromstring(data[part])
        if root.tag != q('chartSpace'):
            continue
        if root.find(q('externalData')) is not None:
            raise ValueError(f'{part} already has an externalData source')
        workbook, refs = workbook_for_chart(root)
        checked = verify_workbook(workbook, refs)
        filename = Path(part).stem + '.xlsx'
        workbook_part = 'ppt/embeddings/' + filename
        if workbook_part in data:
            raise ValueError(f'Workbook path already exists: {workbook_part}')
        data[workbook_part] = workbook
        folder = posixpath.dirname(part)
        relpart = folder + '/_rels/' + posixpath.basename(part) + '.rels'
        rels = E.fromstring(data[relpart]) if relpart in data else E.Element('{'+P+'}Relationships', nsmap={None:P})
        rid = 'rIdChartWorkbook'
        existing_ids = {r.get('Id') for r in rels}
        suffix = 1
        while rid in existing_ids:
            suffix += 1
            rid = f'rIdChartWorkbook{suffix}'
        E.SubElement(rels, '{'+P+'}Relationship', Id=rid, Type=R+'/package', Target=posixpath.relpath(workbook_part, folder))
        data[relpart] = encode(rels)
        external = E.Element(q('externalData'), nsmap={'r':R})
        external.set('{'+R+'}id', rid)
        E.SubElement(external, q('autoUpdate'), val='0')
        later = [x for x in root if E.QName(x).localname in ('printSettings', 'userShapes', 'extLst')]
        if later:
            root.insert(root.index(later[0]), external)
        else:
            root.append(external)
        assert not root.findall('.//c:numLit', NS)
        assert not root.findall('.//c:strLit', NS)
        data[part] = encode(root)
        reports.append({'chart':part,'workbook':workbook_part,'series':len(root.findall('.//c:ser',NS)),'references':len(refs),'checked_cached_points':checked,'workbook_sha256':sha256(workbook).hexdigest()})
    data['[Content_Types].xml'] = encode(content)
    allowed = {'[Content_Types].xml'} | set(chart_parts)
    changed_original = [n for n in original if data[n] != original[n]]
    assert set(changed_original) <= allowed, changed_original
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(args.output, 'w', ZIP_DEFLATED) as target:
        for name, payload in data.items():
            target.writestr(infos[name] if name in infos else name, payload)
    assert sha256(args.source.read_bytes()).hexdigest() == original_hash, 'Input package changed during operation'
    report = {'source':str(args.source.resolve()),'output':str(args.output.resolve()),'source_sha256':original_hash,'output_sha256':sha256(args.output.read_bytes()).hexdigest(),'chart_count':len(reports),'charts':reports,'total_checked_cache_points':sum(r['checked_cached_points'] for r in reports),'changed_original_parts':changed_original,'other_original_parts_byte_identical':True}
    report_path = args.output.with_suffix('.workbooks.json')
    report_path.write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps(report,indent=2))


if __name__ == '__main__':
    main()
