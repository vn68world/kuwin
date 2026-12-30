#!/usr/bin/env python3
"""Read article DOCX files without modifying them; export page-ready source data."""
import json
import re
from pathlib import Path
from docx import Document
from docx.text.paragraph import Paragraph
from docx.table import Table
from docx.oxml.text.paragraph import CT_P
from docx.oxml.table import CT_Tbl

ROOT = Path(__file__).resolve().parent
DOCS = {
    'index.html': 'kuwin.docx',
    'tai-kuwin.html': 'tai-kuwin.docx',
    'dang-ky.html': 'dang-ky.docx',
    'game-kuwin.html': 'game-kuwin.docx',
    'long-ho.html': 'long-ho.docx',
    'ban-ca.html': 'ban-ca.docx',
    'tai-xiu.html': 'tai-xiu.docx',
    'giftcode-kuwin.html': 'giftcode-kuwin.docx',
    'kuwin-web.html': 'kuwin-web.docx',
    'dang-nhap-kuwin.html': 'dang-nhap-kuwin.docx',
    'lay-mat-khau-kuwin.html': 'lay-mat-khau-kuwin.docx',
    'cach-cap-nhat-app-kuwin.html': 'cach-cap-nhat-app-kuwin.docx',
    'dang-ky-loi.html': 'dang-ky-loi.docx',
    'gioi-thieu.html': 'gioi-thieu.docx',
    'lien-he.html': 'lien-he.docx',
    'dieu-khoan-su-dung.html': 'dieu-khoan-su-dung.docx',
    'mien-tru-trach-nhiem.html': 'mien-tru-trach-nhiem.docx',
}

def flatten(value):
    return re.sub(r'\s+', ' ', value or '').strip()

def paragraph_nodes(doc):
    for node in doc.element.body.iterchildren():
        if isinstance(node, CT_P):
            yield ('p', Paragraph(node, doc))
        elif isinstance(node, CT_Tbl):
            yield ('table', Table(node, doc))

def rich_runs(paragraph):
    parts = []
    for child in paragraph._p.iterchildren():
        tag = child.tag.rsplit('}', 1)[-1]
        text = ''.join(child.xpath('.//*[local-name()="t"]/text()')) if tag in ('r', 'hyperlink') else ''
        if not text:
            continue
        if tag == 'hyperlink':
            rid = child.get('{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id')
            rel = paragraph.part.rels.get(rid) if rid else None
            parts.append({'text': text, 'href': rel.target_ref if rel else ''})
        elif tag == 'r':
            parts.append({'text': text, 'href': ''})
    return parts

def table_data(table):
    return [[flatten(cell.text) for cell in row.cells] for row in table.rows]

def table_rich_data(table):
    """Keep hyperlinks in table cells as well as their visible text."""
    rows = []
    for row in table.rows:
        cells = []
        for cell in row.cells:
            runs = []
            for paragraph in cell.paragraphs:
                if runs and paragraph.text:
                    runs.append({'text': ' ', 'href': ''})
                runs.extend(rich_runs(paragraph))
            cells.append(runs)
        rows.append(cells)
    return rows

def metadata_and_specs(nodes):
    paragraphs = [obj for kind, obj in nodes if kind == 'p']
    texts = [flatten(p.text) for p in paragraphs]
    meta = {'title': '', 'description': ''}
    for label, key in [('title', 'title'), ('description', 'description')]:
        idx = next((i for i, text in enumerate(texts) if re.search(rf'(?:^|[、\s]){label}(?:【[^】]*】)?[：:]', text, re.I)), None)
        if idx is not None:
            meta[key] = next((s for s in texts[idx+1:] if s), '')

    specs = []
    # Paragraph-based image specification blocks.
    block = None
    pending = ''
    for text in texts:
        if re.match(r'(图片|Image|Hình)\s*\d+\s*[：:–-]', text, re.I):
            if block:
                specs.append(block)
            block = {'alt': '', 'title': '', 'subject': '', 'filename': '', 'placement': ''}
        if not block:
            continue
        filename = re.search(r'([\w.-]+\.webp)', text, re.I)
        if filename:
            block['filename'] = filename.group(1)
        if '建议位置' in text:
            block['placement'] = text.split('：', 1)[-1].split(':', 1)[-1].strip()
        file_label = re.match(r'(文件名称|文件名|图片名称|Tên ảnh)\s*[：:]?\s*(.*)', text, re.I)
        if file_label:
            if file_label.group(2).strip(): block['filename'] = file_label.group(2).strip()
            else: pending = 'filename'
            continue
        match = re.match(r'((?:图片\s*)?(?:ALT|TITLE)|主题|Topic|Image Title|图片主题|Chủ đề)(?:（[^）]*）)?\s*[：:]?\s*(.*)', text, re.I)
        if match:
            label, value = match.group(1).lower(), match.group(2).strip()
            if not value:
                pending = label
                continue
        elif pending:
            label, value = pending, text
            pending = ''
        else:
            label, value = '', ''
        if label == 'filename' and value:
            block['filename'] = value
        elif label and value:
            if 'alt' in label: block['alt'] = value
            elif 'title' in label: block['title'] = value
            elif label in ('主题', 'topic', '图片主题', 'chủ đề'): block['subject'] = value
    if block:
        specs.append(block)

    # Tables commonly hold a two-column attribute/value specification.
    for kind, table in nodes:
        if kind != 'table':
            continue
        rows = table_data(table)
        pairs = {row[0].strip().lower(): row[1].strip() for row in rows if len(row) > 1}
        filename = next((v for v in pairs.values() if v.lower().endswith('.webp')), '')
        if not filename:
            continue
        spec = next((x for x in specs if x.get('filename') == filename), None)
        if not spec:
            spec = {'alt': '', 'title': '', 'subject': '', 'filename': filename, 'placement': ''}
            specs.append(spec)
        for key, value in pairs.items():
            if key.startswith('alt'): spec['alt'] = value
            elif 'title' in key: spec['title'] = value
            elif any(word in key for word in ('主题', 'topic')): spec['subject'] = value
            elif key in ('文件名称', '文件名', '图片名称'): spec['filename'] = value
    # Some documents keep placement in the outline and ALT/TITLE/file details
    # in separate tables. Join the two sources in image order.
    unnamed = [s for s in specs if not s.get('filename')]
    named = [s for s in specs if s.get('filename')]
    if unnamed and named:
        joined = []
        for i, spec in enumerate(named):
            placement = unnamed[i] if i < len(unnamed) else {}
            joined.append({**placement, **{k:v for k,v in spec.items() if v}})
        specs = joined
    else:
        specs = named
    return meta, specs

def main():
    data_file = ROOT / 'article-data.json'
    output = json.loads(data_file.read_text(encoding='utf-8')) if data_file.exists() else {}
    for page, docname in DOCS.items():
        doc_path = ROOT / 'article' / docname
        if not doc_path.is_file():
            continue
        doc = Document(doc_path)
        nodes = list(paragraph_nodes(doc))
        meta, specs = metadata_and_specs(nodes)
        marker = next((i for i, (kind, obj) in enumerate(nodes) if kind == 'p' and '正文' in obj.text and '----' in obj.text), None)
        if marker is None:
            heading_start = next((i for i, (kind, obj) in enumerate(nodes) if kind == 'p' and obj.style.name.lower().startswith('heading 1') and obj.text.strip() and '篇' not in obj.text), None)
            if heading_start is not None:
                # In documents without an explicit body marker, the first H1 is
                # the article's visible title, so include it in the page body.
                marker = heading_start - 1
        if marker is None:
            raise ValueError(f'Could not find body marker in {docname}')
        body = []
        for kind, obj in nodes[marker+1:]:
            if kind == 'p':
                text = flatten(obj.text)
                style = (obj.style.name or '').lower()
                if not text:
                    continue
                if style.startswith('heading 1'):
                    level = 1
                elif style.startswith('heading 2'):
                    level = 2
                elif style.startswith('heading 3'):
                    level = 3
                else:
                    level = 0
                num_id = obj._p.xpath('./w:pPr/w:numPr/w:numId/@w:val')
                fmt = ''
                if num_id:
                    try:
                        numbering = doc.part.numbering_part.element
                        num = numbering.xpath(f'./w:num[@w:numId="{num_id[0]}"]')[0]
                        abstract_id = num.xpath('./w:abstractNumId/@w:val')[0]
                        abstract = numbering.xpath(f'./w:abstractNum[@w:abstractNumId="{abstract_id}"]')[0]
                        fmt = abstract.xpath('.//*[local-name()="lvl"]/*[local-name()="numFmt"]/@*[local-name()="val"]')[0]
                    except (IndexError, KeyError):
                        pass
                style = (obj.style.name or '').lower()
                # Explicit quote annotations supplied with the source brief.
                quote_phrases = (
                    'Lưu ý bảo mật: Google Play Protect có thể kiểm tra ứng dụng từ nhiều nguồn khác nhau, cảnh báo khi phát hiện ứng dụng có dấu hiệu nguy hiểm và hỗ trợ bảo vệ dữ liệu cá nhân trên thiết bị.',
                    'Khi tạo mật khẩu, nên chọn một mật khẩu riêng cho tài khoản Kuwin, tránh sử dụng lại mật khẩu email hoặc mạng xã hội.',
                    'Hãy dành chút thời gian kiểm tra lại tên đăng nhập và thông tin liên kết trước khi xác nhận.',
                    'Tình huống minh họa:',
                    'Khi chưa rõ nguyên nhân, bạn đừng vội gửi lại mã hoặc thử thêm nhiều mật khẩu.',
                    'Hãy dùng mật khẩu riêng cho tài khoản Kuwin thay vì lặp lại mật khẩu cũ ở nơi khác.',
                )
                # Source documents use either a centered inset (600 twips on
                # both sides) or a left inset with a zero first-line indent
                # for callouts. Ordinary list indentation uses a hanging
                # indent and must not be treated as a blockquote.
                ind = obj._p.xpath('./w:pPr/w:ind')
                ind_attrs = {key.rsplit('}', 1)[-1]: value for key, value in ind[0].attrib.items()} if ind else {}
                indented_callout = level == 0 and not num_id and (
                    (ind_attrs.get('left') == '600' and ind_attrs.get('right') == '600') or
                    (ind_attrs.get('left') == '720' and ind_attrs.get('firstLine') == '0')
                )
                quote = style in ('quote', 'intense quote', 'block text', 'block quote') or bool(obj._p.xpath('./w:pPr/w:pBdr')) or indented_callout or any(phrase in text for phrase in quote_phrases)
                body.append({'type': 'p', 'level': level, 'text': text, 'num_id': num_id[0] if num_id else '', 'num_format': fmt, 'quote': quote, 'runs': rich_runs(obj)})
            else:
                rows = table_data(obj)
                if rows and any(any(cell for cell in row) for row in rows):
                    body.append({'type': 'table', 'rows': rows, 'rich_rows': table_rich_data(obj)})
        output[page] = {'source': docname, **meta, 'images': specs, 'body': body}
    # This source places its SEO and image notes after the article.
    from extract_kuwin_app_article import PAGE, SOURCE, extract
    if (ROOT / 'article' / SOURCE).is_file():
        output[PAGE] = extract()
    data_file.write_text(json.dumps(output, ensure_ascii=False, indent=2), encoding='utf-8')
    print(f'Updated content from {sum(1 for name in DOCS.values() if (ROOT / "article" / name).is_file())} available DOCX files without modifying them.')

if __name__ == '__main__':
    main()
