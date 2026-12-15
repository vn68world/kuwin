#!/usr/bin/env python3
"""Extract the untouched Xác Suất Tài Xỉu DOCX into Kuwin article data."""
from pathlib import Path
from zipfile import ZipFile
from xml.etree import ElementTree as ET
import json
import re

ROOT = Path(__file__).resolve().parent
DOCX = ROOT / 'article' / 'xac-suat-tai-xiu.docx'
DATA = ROOT / 'article-data.json'
W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
NS = {'w': W, 'r': R}

def tag(name):
    return f'{{{W}}}{name}'

def text_of(node):
    return ''.join((item.text or '') for item in node.findall('.//w:t', NS))

def flatten(value):
    return re.sub(r'\s+', ' ', value or '').strip()

def parse():
    with ZipFile(DOCX) as archive:
        document = ET.fromstring(archive.read('word/document.xml'))
        rels = ET.fromstring(archive.read('word/_rels/document.xml.rels'))
        relationships = {item.attrib['Id']: item.attrib['Target'] for item in rels}
        styles_root = ET.fromstring(archive.read('word/styles.xml'))
        style_names = {}
        for style in styles_root.findall('w:style', NS):
            sid = style.attrib.get(tag('styleId'), '')
            name = style.find('w:name', NS)
            style_names[sid] = (name.attrib.get(tag('val'), '') if name is not None else '').lower()
        body = document.find('w:body', NS)
        nodes = list(body)

        paragraphs = []
        for node in nodes:
            if node.tag != tag('p'):
                continue
            raw = text_of(node)
            style = node.find('w:pPr/w:pStyle', NS)
            sid = style.attrib.get(tag('val'), '') if style is not None else ''
            paragraphs.append((node, flatten(raw), style_names.get(sid, ''), sid))

        title = next(t for _, t, _, _ in paragraphs if t.startswith('Xác Suất Tài Xỉu Bao Nhiêu?'))
        description = next(t for _, t, _, _ in paragraphs if t.startswith('Xác suất tài xỉu được tính từ'))
        body_title = 'Xác Suất Tài Xỉu – Cách Tính Từ 216 Kết Quả Của Ba Viên Xúc Xắc'
        start = next(i for i, (node, t, style, _) in enumerate(paragraphs)
                    if t == body_title and style == 'heading 1')

        image_specs = [
            {'filename':'xac-suat-tai-xiu-216-ket-qua.svg','alt':'Minh họa xác suất tài xỉu từ 216 kết quả của ba xúc xắc','title':'Bảng xác suất tài xỉu theo 216 kết quả của ba viên xúc xắc','subject':'Xác suất tài xỉu: sơ đồ 216 kết quả của ba viên xúc xắc','placement':'引言'},
            {'filename':'xac-suat-tai-xiu-tong-diem-3-18.svg','alt':'Biểu đồ cột xác suất tài xỉu, cao nhất ở tổng điểm 10 và 11','title':'Xác suất tài xỉu: tổng điểm 10 và 11 xuất hiện nhiều nhất','subject':'Biểu đồ xác suất tài xỉu theo tổng điểm xúc xắc từ 3 đến 18','placement':'Xác Suất Tổng Điểm Xúc Xắc Từ 3 Đến 18 Khác Nhau Thế Nào?'},
            {'filename':'xac-suat-tai-xiu-48-61-phan-tram.svg','alt':'Bảng xác suất tài xỉu: Tài 48,61%, Xỉu 48,61%, bộ ba 2,78%','title':'Xác suất tài xỉu: 48,61% vì bộ ba đồng nhất chiếm 2,78%','subject':'Bảng so sánh xác suất tài xỉu 48,61% và 50% theo ba mô hình','placement':'Xác Suất, Tỷ Lệ Trả Thưởng Và RTP: Đọc Con Số Trên Nền Tảng Thế Nào?'}
        ]
        body = []
        seen_start = False
        for node in nodes:
            if node.tag == tag('p'):
                raw = text_of(node)
                txt = flatten(raw)
                style_el = node.find('w:pPr/w:pStyle', NS)
                sid = style_el.attrib.get(tag('val'), '') if style_el is not None else ''
                style = style_names.get(sid, '')
                if not seen_start:
                    if txt == body_title and style == 'heading 1':
                        seen_start = True
                    else:
                        continue
                if not txt:
                    continue
                level = 1 if style.startswith('heading 1') else 2 if style.startswith('heading 2') else 3 if style.startswith('heading 3') else 0
                runs = []
                ppr = node.find('w:pPr', NS)
                num_id = ppr.find('w:numPr/w:numId', NS) if ppr is not None else None
                num_val = num_id.attrib.get(tag('val'), '') if num_id is not None else ''
                for child in node:
                    if child.tag == tag('r'):
                        value = text_of(child)
                        if value:
                            runs.append({'text':value,'href':''})
                    elif child.tag == tag('hyperlink'):
                        value = text_of(child)
                        rid = child.attrib.get(f'{{{R}}}id', '')
                        href = relationships.get(rid, '')
                        if value:
                            # Convert links belonging to the source site to equivalent Kuwin pages.
                            href = href.replace('https://topgamebai.it.com/tai-xiu-doi-thuong','/tai-xiu')
                            href = href.replace('https://topgamebai.it.com/xoc-dia/','/game-kuwin')
                            href = href.replace('https://topgamebai.it.com/blog','/game-kuwin')
                            href = href.replace('https://topgamebai.it.com/game-bai/','/game-kuwin')
                            runs.append({'text':value,'href':href})
                body.append({'type':'p','level':level,'text':txt,'num_id':num_val,
                             'num_format':'bullet' if num_val else '', 'quote':False,'runs':runs})
            elif node.tag == tag('tbl') and seen_start:
                rows=[]
                for tr in node.findall('w:tr', NS):
                    rows.append([flatten(text_of(tc)) for tc in tr.findall('w:tc', NS)])
                if rows and any(any(cell for cell in row) for row in rows):
                    body.append({'type':'table','rows':rows})
        data=json.loads(DATA.read_text(encoding='utf-8'))
        data['xac-suat-tai-xiu.html']={'source':DOCX.name,'title':title,'description':description,'images':image_specs,'body':body}
        DATA.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf-8')
        print(f'Extracted {len(body)} body blocks and {len(image_specs)} image specs from {DOCX.name}.')

if __name__ == '__main__':
    parse()
