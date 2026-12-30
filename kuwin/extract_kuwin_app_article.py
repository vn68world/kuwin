"""Extract the article-first Kuwin app troubleshooting DOCX without changing it."""
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parent
SOURCE = '01-kuwin-app-khong-mo-duoc.docx'
PAGE = 'kuwin-app-khong-mo-duoc.html'
W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
NS = {'w': W}


def extract():
    with ZipFile(ROOT / 'article' / SOURCE) as archive:
        document = ET.fromstring(archive.read('word/document.xml'))
        relationships = ET.fromstring(archive.read('word/_rels/document.xml.rels'))
    links = {item.get('Id'): item.get('Target', '') for item in relationships}

    def text_of(element):
        return ''.join(node.text or '' for node in element.findall('.//w:t', NS))

    paragraphs = []
    for p in document.find('w:body', NS):
        if p.tag != f'{{{W}}}p':
            continue
        style = p.find('w:pPr/w:pStyle', NS)
        runs = []
        for child in p:
            if child.tag in (f'{{{W}}}r', f'{{{W}}}hyperlink'):
                label = text_of(child)
                if label:
                    runs.append({'text': label, 'href': links.get(child.get(f'{{{R}}}id'), '')})
        label = text_of(p).strip()
        if label:
            paragraphs.append((style.get(f'{{{W}}}val', '') if style is not None else '', label, runs))

    end = next(i for i, (_, label, _) in enumerate(paragraphs) if label == 'SEO & Image Information')
    body = []
    for style, label, runs in paragraphs[:end]:
        level = {'Heading1': 1, 'Heading2': 2, 'Heading3': 3}.get(style, 0)
        body.append({'type': 'p', 'level': level, 'text': label, 'num_id': '',
                     'num_format': '', 'quote': style == 'Quote', 'runs': runs})
    # Place the homepage link in the section comparing app and browser behavior.
    comparison = next(block for block in body if block['text'].startswith('Nếu một trang web mở được nhưng ứng dụng'))
    comparison['runs'].extend([{'text': ' Khi kiểm tra địa chỉ truy cập, bạn có thể tham khảo ', 'href': ''},
                          {'text': 'trang chủ Kuwin', 'href': '/'},
                          {'text': '.', 'href': ''}])
    comparison['text'] += ' Khi kiểm tra địa chỉ truy cập, bạn có thể tham khảo trang chủ Kuwin.'
    # Questions are ordinary paragraphs in this source. Give them heading levels
    # so the shared FAQ renderer and table of contents can include each question.
    faq = next(i for i, block in enumerate(body) if block['text'] == 'Câu hỏi bổ sung về lỗi mở ứng dụng')
    for block in body[faq + 1:]:
        if block['text'].endswith('?'):
            block['level'] = 3

    # Editorial subheadings group the existing paragraphs under this section.
    subheadings = {
        'Nếu một trang web mở được nhưng ứng dụng vẫn tự đóng': 'So sánh biểu hiện trên ứng dụng và trình duyệt',
        'Trên iPhone, bạn có thể xem ứng dụng': 'Kiểm tra thông tin thiết bị trên iPhone và Android',
        'Nếu điện thoại có nhiều tài khoản người dùng': 'Ghi lại kết quả khi thay đổi từng điều kiện',
    }
    for index in range(len(body) - 1, -1, -1):
        for prefix, heading in subheadings.items():
            if body[index]['text'].startswith(prefix):
                body.insert(index, {'type': 'p', 'level': 3, 'text': heading,
                                    'num_id': '', 'num_format': '', 'quote': False,
                                    'runs': [{'text': heading, 'href': ''}]})
                break

    title = next(re.sub(r'^Title\s*\(\d+\)\s*', '', label) for _, label, _ in paragraphs if re.match(r'^Title\s*\(', label))
    description = next(re.sub(r'^Description\s*\(\d+\)\s*', '', label) for _, label, _ in paragraphs if re.match(r'^Description\s*\(', label))
    images = []
    for i, (style, label, _) in enumerate(paragraphs):
        match = re.fullmatch(r'Hình (\d+)', label)
        if not match:
            continue
        values = [item[1] for item in paragraphs[i + 1:i + 5]]
        subject, image_title, alt = [re.sub(r'^(?:Chủ đề|Title|ALT)\s*\(\d+\)\s*', '', value) for value in values[:3]]
        number = match.group(1)
        images.append({'subject': subject, 'title': image_title, 'alt': alt,
                       'filename': f'01-kuwin-app-khong-mo-duoc/kuwin-app-khong-mo-{number}.webp',
                       'placement': ''})
    if len(images) != 3 or not body or not title or not description:
        raise ValueError('Unexpected article structure')
    return {'source': SOURCE, 'title': title, 'description': description, 'images': images, 'body': body}


if __name__ == '__main__':
    path = ROOT / 'article-data.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    data[PAGE] = extract()
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'Updated {PAGE}')
