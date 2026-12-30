#!/usr/bin/env ruby
# Build static pages from the untouched Word articles and shared templates.
require 'fileutils'
require 'json'
require 'date'

ROOT = File.expand_path(__dir__)
ARTICLE_DATA = JSON.parse(File.read(File.join(ROOT, 'article-data.json')))
APK_URL = 'https://app.adjust.com/1y6wcysf?redirect=https%3A%2F%2Fvn68casino.com%2Fapp%2Fapk%2FVN68-release.apk'
IOS_URL = 'https://vn68casino.com/app/h5/lp.html'
PAGES = [
  {file:'index.html',slug:'',nav:'TRANG CHỦ'},
  {file:'tai-kuwin.html',slug:'tai-kuwin',nav:'Tải Kuwin'},
  {file:'dang-ky.html',slug:'dang-ky',nav:'Đăng Ký'},
  {file:'game-kuwin.html',slug:'game-kuwin',nav:'Game Kuwin'},
  {file:'long-ho.html',slug:'long-ho',nav:'Long Hổ'},
  {file:'ban-ca.html',slug:'ban-ca',nav:'Bắn Cá'},
  {file:'tai-xiu.html',slug:'tai-xiu',nav:'Tài Xỉu'},
  {file:'giftcode-kuwin.html',slug:'giftcode-kuwin',nav:'Giftcode'},
  {file:'blog.html',slug:'blog',nav:'Blog',listing:true,title:'Blog Kuwin – Hướng Dẫn Và Thông Tin Hữu Ích',description:'Khám phá các bài viết hướng dẫn về Kuwin, cách truy cập bằng trình duyệt, thông tin ứng dụng và mẹo sử dụng an toàn.'},
  # Article dates use the date the user sends the source document.
  {file:'kuwin-web.html',slug:'kuwin-web',nav:'Kuwin Web',published_at:'2026-11-17',modified_at:'2026-11-17'},
  {file:'dang-nhap-kuwin.html',slug:'dang-nhap-kuwin',nav:'Đăng Nhập Kuwin',published_at:'2026-11-25',modified_at:'2026-11-25'},
  {file:'lay-mat-khau-kuwin.html',slug:'lay-mat-khau-kuwin',nav:'Lấy Mật Khẩu Kuwin',published_at:'2026-12-03',modified_at:'2026-12-03'},
  {file:'cach-cap-nhat-app-kuwin.html',slug:'cach-cap-nhat-app-kuwin',nav:'Cách Cập Nhật App Kuwin',published_at:'2026-12-10',modified_at:'2026-12-10'},
  {file:'dang-ky-loi.html',slug:'dang-ky-loi',nav:'Kuwin Đăng Ký Lỗi',parent_slug:'dang-ky',published_at:'2026-12-16',modified_at:'2026-12-16',trailing_slash:true},
  {file:'kuwin-app-khong-mo-duoc.html',slug:'kuwin-app-khong-mo-duoc',nav:'Kuwin App Không Mở',parent_slug:'tai-kuwin',published_at:'2026-12-30',modified_at:'2026-12-30',trailing_slash:true},
  {file:'gioi-thieu.html',slug:'gioi-thieu',nav:'Giới Thiệu'},
  {file:'lien-he.html',slug:'lien-he',nav:'Liên Hệ'},
  {file:'dieu-khoan-su-dung.html',slug:'dieu-khoan-su-dung',nav:'Điều Khoản Sử Dụng'},
  {file:'mien-tru-trach-nhiem.html',slug:'mien-tru-trach-nhiem',nav:'Miễn Trừ Trách Nhiệm'}
]
IMAGE_PLACEMENT_OVERRIDES = {
  'gioi-thieu.html' => {
    'gioi-thieu-kuwin-chuyen-muc.webp' => 'Nguồn thông tin và nguyên tắc biên tập của Kuwingame'
  },
  'dang-ky-loi.html' => {
    'kuwin-dang-ky-loi-kiem-tra.webp' => 'Xác Nhận Trạng Thái Sau Khi Gửi Thông Tin',
    'kuwin-dang-ky-loi-bao-mat.webp' => 'Lưu Ý Bảo Mật Khi Xử Lý Lỗi Đăng Ký Kuwin'
  },
  'kuwin-app-khong-mo-duoc.html' => {
    '01-kuwin-app-khong-mo-duoc/kuwin-app-khong-mo-2.webp' => 'Kiểm tra dung lượng và kết nối trên điện thoại',
    '01-kuwin-app-khong-mo-duoc/kuwin-app-khong-mo-3.webp' => 'Phân biệt lỗi ứng dụng và lỗi trình duyệt'
  }
}

def page_path(page)
  return '/' if page[:slug].to_s.empty?
  "/#{page[:slug]}#{page[:trailing_slash] ? '/' : ''}"
end

HEADER = <<~HTML
  <header class="site-header">
    <div class="header-top">
      <a class="brand" href="/" aria-label="Kuwin – Trang chủ"><img src="/assets/favicon-512x512.png" alt="Logo Kuwin" title="Kuwin" subject="Logo thương hiệu Kuwin"></a>
      <div class="header-actions"><a class="button" href="#{APK_URL}" target="_blank" rel="noopener noreferrer">Kuwin APK</a><a class="button button-light" href="#{IOS_URL}" target="_blank" rel="noopener noreferrer">Kuwin iOS</a></div>
      <button class="menu-toggle" type="button" aria-expanded="false" aria-controls="primary-nav" aria-label="Mở menu">☰</button>
    </div>
    <nav class="main-nav" id="primary-nav" aria-label="Menu chính">
      <a href="/">TRANG CHỦ</a><a href="/tai-kuwin">Tải Kuwin</a><a href="/dang-ky">Đăng Ký</a><a href="/game-kuwin">Game Kuwin</a><a href="/long-ho">Long Hổ</a><a href="/ban-ca">Bắn Cá</a><a href="/tai-xiu">Tài Xỉu</a><a href="/giftcode-kuwin">Giftcode</a><a href="/blog">Blog</a>
    </nav>
  </header>
HTML
FOOTER = <<~HTML
  <footer class="site-footer"><div class="footer-inner">
    <a class="footer-logo" href="/" aria-label="Kuwin – Trang chủ"><img src="/assets/favicon-512x512.png" alt="Logo Kuwin" title="Kuwin" subject="Logo thương hiệu Kuwin"></a>
    <nav class="footer-pages" aria-label="Thông tin website"><a href="/gioi-thieu">Giới Thiệu</a><a href="/lien-he">Liên Hệ</a><a href="/dieu-khoan-su-dung">Điều Khoản Sử Dụng</a><a href="/mien-tru-trach-nhiem">Miễn Trừ Trách Nhiệm</a></nav>
    <p><a href="https://kuwingame.co.com/"><strong>Kuwingame</strong></a> là website chuyên cung cấp thông tin về thương hiệu Kuwin, các trò chơi, ứng dụng và những nội dung hướng dẫn liên quan. Website tập trung giới thiệu Game Kuwin, Long Hổ, Bắn Cá, Tài Xỉu, hướng dẫn tải và cài đặt ứng dụng, đăng ký tài khoản, sử dụng Giftcode cũng như giải đáp các vấn đề thường gặp trong quá trình sử dụng.</p>
    <div class="footer-actions"><a class="button" href="#{APK_URL}" target="_blank" rel="noopener noreferrer">Kuwin APK</a><a class="button button-outline" href="#{IOS_URL}" target="_blank" rel="noopener noreferrer">Kuwin iOS</a></div>
    <small>© 2026 Kuwin. Thông tin tham khảo dành cho người trưởng thành.</small>
  </div></footer>
  <a class="telegram" href="https://t.me/vn123apps" target="_blank" rel="noopener noreferrer" aria-label="Liên hệ Kuwin qua Telegram"><img src="/assets/telegram.png" alt="Telegram Kuwin" title="Liên hệ hỗ trợ Kuwin trên Telegram" subject="Kênh liên hệ hỗ trợ"></a>
HTML

def esc(value)
  value.to_s.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;').gsub('"', '&quot;')
end

def clean_image_label(value)
  value.to_s.gsub(/（\s*\d+\s*字符\s*）|\(\s*\d+\s*(?:characters?|chars?)\s*\)/i, '').strip
end

def inline_html(block)
  runs = block['runs'] || []
  return esc(block['text']) if runs.empty?
  runs.map do |run|
    content = esc(run['text'])
    href = run['href'].to_s
    if href.empty? || run['text'].to_s.strip.empty?
      content
    else
      "<a href=\"#{esc(href)}\">#{content}</a>"
    end
  end.join
end

def tidy_text(value)
  value.to_s.gsub(/[【】]/, '').gsub(/这个h2标题下/, '').strip
end

def clean_article_heading(value)
  value.to_s.sub(/\A\s*第\s*\d+\s*篇[、，,:：\s]*/, '').strip
end

def image_html(spec)
  file = spec['filename']
  raise "Image asset is missing: #{file}" unless File.file?(File.join(ROOT, 'assets', file))
  alt = clean_image_label(spec['alt'])
  title = clean_image_label(spec['title'])
  subject = clean_image_label(spec['subject'])
  <<~HTML
    <figure class="feature-image">
      <img src="/assets/#{esc(file)}" alt="#{esc(alt)}" title="#{esc(title)}" subject="#{esc(subject)}" loading="lazy">
      <figcaption>#{esc(subject)}</figcaption>
    </figure>
  HTML
end

def article_body(data, page_file = nil)
  blocks = data.fetch('body')
  specs = data.fetch('images')
  raise "Expected at least one image description, got #{specs.length}" if specs.empty?
  faq_start = blocks.index { |b| faq_block?(b) }
  faq_level = faq_start && blocks[faq_start]['level'].to_i
  faq_end = faq_start && ((faq_start + 1...blocks.length).find do |i|
    level = blocks[i]['level'].to_i
    blocks[i]['type'] == 'p' && level >= 2 && level <= faq_level
  end || blocks.length)
  inserts = Hash.new { |h, k| h[k] = [] }
  headings = blocks.each_index.select { |i| blocks[i]['type'] == 'p' && blocks[i]['level'] == 2 }
  toc_enabled = page_file && PAGES.any? { |page| page[:file] == page_file && page[:published_at] }
  toc_items = []
  if toc_enabled
    blocks.each_index do |i|
      block = blocks[i]
      next unless block['type'] == 'p'
      level = block['level'].to_i
      if faq_start && i == faq_start
        toc_items << [i, block['text'], 2]
      elsif faq_start && i > faq_start && i < faq_end
        toc_items << [i, block['text'], 3] if level == 3
      elsif [2, 3].include?(level) && !block['text'].match?(/câu hỏi|faq/i)
        toc_items << [i, block['text'], level]
      end
    end
  end
  toc = if toc_items.any?
    section_number = 0
    subsection_number = 0
    items = +''
    parent_open = false
    children_open = false
    toc_items.each do |index, title, level|
      if level == 2
        if children_open
          items << '</ol>'
          children_open = false
        end
        items << '</li>' if parent_open
        section_number += 1
        subsection_number = 0
        number = section_number.to_s
        items << %(<li class="toc-level-2"><a href="#article-section-#{index}"><span class="toc-number">#{number}</span> #{esc(title)}</a>)
        parent_open = true
      else
        subsection_number += 1
        number = "#{section_number}.#{subsection_number}"
        if parent_open
          unless children_open
            items << '<ol>'
            children_open = true
          end
          items << %(<li class="toc-level-3"><a href="#article-section-#{index}"><span class="toc-number">#{number}</span> #{esc(title)}</a></li>)
        end
      end
    end
    items << '</ol>' if children_open
    items << '</li>' if parent_open
    %(<nav class="article-toc" aria-label="Mục lục bài viết"><details open><summary><span>Mục lục</span> <span class="toc-toggle-label"><span class="toc-hide">[ thu gọn ]</span><span class="toc-show">[ mở rộng ]</span></span></summary><ol>#{items}</ol></details></nav>)
  else
    ''
  end
  first_image_index = nil
  specs.each_with_index do |spec, img_index|
    placement = IMAGE_PLACEMENT_OVERRIDES.dig(page_file, spec['filename']) || tidy_text(spec['placement'])
    target = nil
    if img_index.zero? || placement.include?('引言')
      intro_ps = blocks.each_index.select { |i| blocks[i]['type'] == 'p' && blocks[i]['level'].zero? }
      target = intro_ps[1] || intro_ps[0]
      target += 1 if target
      target ||= 2
    else
      needle = placement.sub(/^[:：]/, '').strip
      target = headings.find { |i| blocks[i]['text'].downcase.include?(needle.downcase) } unless needle.empty?
      if target.nil?
        target = headings[((img_index * headings.length) / 3).clamp(0, [headings.length - 1, 0].max)]
      end
      target += 1 if target
    end
    target ||= blocks.length
    image_markup = image_html(spec)
    image_markup << toc if img_index.zero?
    inserts[target] << image_markup
    first_image_index ||= target if img_index.zero?
    toc = '' if img_index.zero?
  end

  out = +''
  i = 0
  while i < blocks.length
    block = blocks[i]
    if faq_start && i >= faq_start && i < faq_end
      i += 1
      next
    end
    inserts[i].each { |html| out << html }
    if block['type'] == 'table'
      rows = block['rows']
      rich_rows = block['rich_rows'] || []
      out << '<div class="table-scroll"><table><tbody>'
      rows.each_with_index do |row, row_i|
        out << '<tr>'
        row.each_with_index do |cell, cell_index|
          tag = row_i.zero? ? 'th' : 'td'
          runs = rich_rows.dig(row_i, cell_index)
          content = runs ? inline_html({'runs' => runs}) : esc(cell)
          out << "<#{tag}>#{content}</#{tag}>"
        end
        out << '</tr>'
      end
      out << '</tbody></table></div>'
      i += 1
      next
    end
    text = block['text']
    level = block['level'].to_i
    if level == 1
      out << "<h1>#{esc(clean_article_heading(text))}</h1>"
    elsif level == 2
      in_toc = toc_items.any? { |item| item[0] == i }
    out << (in_toc ? "<h2 id=\"article-section-#{i}\">#{esc(text)}</h2>" : "<h2>#{esc(text)}</h2>")
    elsif level == 3
      in_toc = toc_items.any? { |item| item[0] == i }
      out << (in_toc ? "<h3 id=\"article-section-#{i}\">#{esc(text)}</h3>" : "<h3>#{esc(text)}</h3>")
    else
      if !block['num_id'].to_s.empty?
        list_tag = block['num_format'] == 'bullet' ? 'ul' : 'ol'
        list_id = block['num_id']
        out << "<#{list_tag} class=\"article-list\">"
        while i < blocks.length && blocks[i]['type'] == 'p' && blocks[i]['level'].to_i.zero? && blocks[i]['num_id'].to_s == list_id
          inserts[i].each { |html| out << html }
          out << "<li>#{inline_html(blocks[i])}</li>"
          i += 1
        end
        out << "</#{list_tag}>"
        next
      elsif block['quote'] || text.match?(/^(Lưu ý|Mẹo nhỏ|Gợi ý cho người mới):/i)
        out << "<blockquote>#{inline_html(block)}</blockquote>"
      else
        out << "<p>#{inline_html(block)}</p>"
      end
    end
    i += 1
  end
  inserts[blocks.length].each { |html| out << html }
  if first_image_index == blocks.length && !toc.empty?
    out << toc
    toc = ''
  end
  out
end

def faq_heading?(text)
  text.to_s.match?(/câu hỏi|faq|giải đáp những thắc mắc phổ biến/i)
end

def faq_block?(block)
  block['type'] == 'p' && [2, 3].include?(block['level'].to_i) && faq_heading?(block['text'])
end

def faq_markup(data)
  blocks = data.fetch('body')
  start = blocks.index { |b| faq_block?(b) }
  return ['', [], ''] unless start
  title = blocks[start]['text']
  faq_level = blocks[start]['level'].to_i
  questions = []
  has_subheadings = faq_level == 2 && blocks[(start + 1)..].to_a.take_while { |b| !(b['type'] == 'p' && b['level'].to_i == 2) }.any? { |b| b['type'] == 'p' && b['level'].to_i == 3 }
  leading_html = []
  trailing_html = []
  found_question = false
  i = start + 1
  while i < blocks.length
    b = blocks[i]
    level = b['level'].to_i
    break if b['type'] == 'p' && level >= 2 && level <= faq_level
    if b['type'] == 'p' && b['level'].to_i == 3
      answer_text = []
      answer_html = []
      j = i + 1
      while j < blocks.length && !(blocks[j]['type'] == 'p' && blocks[j]['level'].to_i >= 2)
        if blocks[j]['type'] == 'p' && blocks[j]['level'].to_i.zero?
          answer_text << blocks[j]['text']
          rendered_answer = inline_html(blocks[j])
          answer_html << (blocks[j]['quote'] ? "<blockquote>#{rendered_answer}</blockquote>" : "<p>#{rendered_answer}</p>")
        end
        j += 1
      end
      unless answer_text.empty?
        questions << {'q'=>b['text'], 'a'=>answer_text.join(' '), 'html'=>answer_html.join(' '), 'id'=>"article-section-#{i}"}
        found_question = true
      end
      i = j
    elsif !has_subheadings && b['type'] == 'p' && b['level'].to_i.zero? && b['text'].to_s.match?(/[?？]\s*\z/)
      answer = blocks[i + 1]
      if answer && answer['type'] == 'p' && answer['level'].to_i.zero?
        rendered_answer = inline_html(answer)
        answer_html = answer['quote'] ? "<blockquote>#{rendered_answer}</blockquote>" : "<p>#{rendered_answer}</p>"
        questions << {'q'=>b['text'], 'a'=>answer['text'], 'html'=>answer_html, 'id'=>"article-section-#{i}"}
        found_question = true
        i += 2
      else
        i += 1
      end
    elsif b['type'] == 'p' && b['level'].to_i.zero?
      rendered = inline_html(b)
      markup = b['quote'] ? "<blockquote>#{rendered}</blockquote>" : "<p>#{rendered}</p>"
      (found_question ? trailing_html : leading_html) << markup
      i += 1
    else
      i += 1
    end
  end
  items_html = questions.map { |q| "<details class=\"faq-item\"><summary id=\"#{esc(q['id'])}\">#{esc(q['q'])}</summary><div class=\"faq-answer\">#{q['html']}</div></details>" }.join
  html = leading_html.join + items_html + trailing_html.join
  [html, questions, title]
end

PAGES.each do |page|
  if page[:listing]
    post = ARTICLE_DATA.fetch('kuwin-web.html')
    data = {'title'=>page[:title], 'description'=>page[:description], 'images'=>post.fetch('images'), 'body'=>[]}
    faq_html, faq_items, faq_title = ['', [], '']
  elsif page[:body]
    data = {
      'title' => page[:title], 'description' => page[:description],
      'images' => [], 'body' => page[:body].map { |level, text| {'type'=>'p', 'level'=>{'h1'=>1,'h2'=>2,'p'=>0}[level], 'text'=>text, 'runs'=>[]} }
    }
    faq_html, faq_items, faq_title = ['', [], '']
  else
  data = ARTICLE_DATA.fetch(page[:file])
  faq_html, faq_items, faq_title = faq_markup(data)
  end
  canonical = "https://kuwingame.co.com#{page_path(page)}"
  faq_heading_index = data.fetch('body', []).each_index.find { |i| faq_block?(data['body'][i]) }
  faq_title_id = faq_heading_index ? "article-section-#{faq_heading_index}" : ''
  published_time = page[:published_at] && "#{page[:published_at]}T00:00:00+07:00"
  modified_time = page[:modified_at] && "#{page[:modified_at]}T00:00:00+07:00"
  date_meta = published_time ? "<meta property=\"article:published_time\" content=\"#{published_time}\"><meta property=\"article:modified_time\" content=\"#{modified_time}\">" : ''
  breadcrumb = if page[:slug].empty?
    ''
  elsif page[:slug] == 'cach-cap-nhat-app-kuwin'
    '<nav class="breadcrumbs" aria-label="Breadcrumb"><a href="/">Kuwin</a><span aria-hidden="true"> › </span><a href="/tai-kuwin">Tải Kuwin</a><span aria-hidden="true"> › </span><span aria-current="page">'+esc(page[:nav])+'</span></nav>'
  elsif page[:parent_slug]
    parent = PAGES.find { |entry| entry[:slug] == page[:parent_slug] }
    '<nav class="breadcrumbs" aria-label="Breadcrumb"><a href="/">Kuwin</a><span aria-hidden="true"> › </span><a href="/'+esc(page[:parent_slug])+'">'+esc(parent ? parent[:nav] : page[:parent_slug])+'</a><span aria-hidden="true"> › </span><span aria-current="page">'+esc(page[:nav])+'</span></nav>'
  else
    '<nav class="breadcrumbs" aria-label="Breadcrumb"><a href="/">Kuwin</a><span aria-hidden="true"> › </span><span aria-current="page">'+esc(page[:nav])+'</span></nav>'
  end
  hero = if page[:slug].empty?
    <<~HTML
      <section class="hero" aria-label="Kuwin banner"><img src="/assets/kunwin-banner.webp" alt="Kuwin – banner giới thiệu thương hiệu" title="Banner Kuwin" subject="Banner thương hiệu Kuwin" fetchpriority="high"></section>
      <div class="download-strip" aria-label="Tải ứng dụng Kuwin">
        <a href="#{APK_URL}" target="_blank" rel="noopener noreferrer" aria-label="Tải Kuwin APK"><img src="/assets/download-apk.png" alt="Tải Kuwin APK" title="Tải ứng dụng Kuwin APK" subject="Nút tải ứng dụng Android"></a>
        <a href="#{IOS_URL}" target="_blank" rel="noopener noreferrer" aria-label="Tải Kuwin iOS"><img src="/assets/download-ios.png" alt="Tải Kuwin iOS" title="Tải ứng dụng Kuwin iOS" subject="Nút tải ứng dụng iOS"></a>
      </div>
    HTML
  else
    ''
  end
  featured = data.fetch('images').first
  featured_url = featured ? "https://kuwingame.co.com/assets/#{featured['filename']}" : 'https://kuwingame.co.com/assets/favicon-512x512.png'
  featured_alt = featured ? featured['alt'].to_s : 'Giới thiệu Kuwin'
  article_content = if page[:listing]
    posts = PAGES.select { |entry| entry[:published_at] && ARTICLE_DATA.key?(entry[:file]) }
                 .sort_by { |entry| entry[:published_at] }
                 .reverse
                 .map { |entry| [ARTICLE_DATA.fetch(entry[:file]), entry] }
    cards = posts.map do |post, post_page|
      image = post.fetch('images').first
      post_date = Date.parse(post_page.fetch(:published_at))
      <<~CARD
        <article class="blog-card">
          <a class="blog-card-image" href="#{page_path(post_page)}" aria-label="Đọc bài #{esc(post['title'])}">
            <img src="/assets/#{esc(image['filename'])}" alt="#{esc(clean_image_label(image['alt']))}" title="#{esc(clean_image_label(image['title']))}" subject="#{esc(clean_image_label(image['subject']))}" loading="lazy">
          </a>
          <div class="blog-card-content">
            <time class="blog-card-date" datetime="#{post_date.iso8601}">#{post_date.strftime('%d/%m/%Y')}</time>
            <h2><a href="#{page_path(post_page)}">#{esc(post['title'])}</a></h2>
            <p>#{esc(post['description'])}</p>
            <a class="blog-card-more" href="#{page_path(post_page)}">Đọc bài viết <span aria-hidden="true">→</span></a>
          </div>
        </article>
      CARD
    end.join
    <<~HTML
      <h1>Blog Kuwin</h1>
      <p class="blog-intro">Bài viết hướng dẫn và thông tin tham khảo về Kuwin.</p>
      <div class="blog-grid blog-listing-grid">
        #{cards}
      </div>
    HTML
  elsif page[:body]
    data['body'].map{|b| b['level']==1 ? "<h1>#{esc(b['text'])}</h1>" : b['level']==2 ? "<h2>#{esc(b['text'])}</h2>" : "<p>#{esc(b['text'])}</p>"}.join
  else
    article_body(data, page[:file])
  end
  if !page[:body] && !page[:listing] && !data.fetch('body').any? { |block| block['type'] == 'p' && block['level'].to_i == 1 }
    article_content = "<h1>#{esc(data['title'])}</h1>" + article_content
  end
  if published_time
    display_date = Date.parse(page[:published_at]).strftime('%d/%m/%Y')
    article_content = article_content.sub('</h1>', "</h1><p class=\"article-date\"><time datetime=\"#{page[:published_at]}\">Cập nhật: #{display_date}</time></p>")
  end
  blog_sidebar = ''
  if page[:published_at]
    latest = PAGES.select { |entry| entry[:published_at] && ARTICLE_DATA.key?(entry[:file]) }
                  .sort_by { |entry| entry[:published_at] }.reverse.first(6)
    links = latest.map do |entry|
      post = ARTICLE_DATA.fetch(entry[:file]); date = Date.parse(entry[:published_at])
      image = post.fetch('images').first
      %(<li><a class="blog-sidebar-thumb" href="#{page_path(entry)}" aria-label="#{esc(post['title'])}"><img src="/assets/#{esc(image['filename'])}" alt="#{esc(clean_image_label(image['alt']))}" title="#{esc(clean_image_label(image['title']))}" subject="#{esc(clean_image_label(image['subject']))}" loading="lazy"></a><div class="blog-sidebar-copy"><time datetime="#{date.iso8601}">#{date.strftime('%d/%m/%Y')}</time><a href="#{page_path(entry)}">#{esc(post['title'])}</a></div></li>)
    end.join
    blog_sidebar = %(<aside class="blog-sidebar"><h2>Bài viết Blog mới nhất KUWIN</h2><ul>#{links}</ul></aside>)
  end
  if !page[:listing] && !page[:published_at]
    recent_posts = PAGES.select { |entry| entry[:published_at] && ARTICLE_DATA.key?(entry[:file]) }
                        .sort_by { |entry| entry[:published_at] }.reverse.first(6)
    recent_cards = recent_posts.map do |entry|
      post = ARTICLE_DATA.fetch(entry[:file]); image = post.fetch('images').first
      date = Date.parse(entry[:published_at])
      %(<article class="blog-card"><a class="blog-card-image" href="#{page_path(entry)}"><img src="/assets/#{esc(image['filename'])}" alt="#{esc(clean_image_label(image['alt']))}" title="#{esc(clean_image_label(image['title']))}" subject="#{esc(clean_image_label(image['subject']))}" loading="lazy"></a><div class="blog-card-content"><time class="blog-card-date" datetime="#{date.iso8601}">#{date.strftime('%d/%m/%Y')}</time><h3><a href="#{page_path(entry)}">#{esc(post['title'])}</a></h3><p>#{esc(post['description'])}</p><a class="blog-card-more" href="#{page_path(entry)}">Đọc bài viết →</a></div></article>)
    end.join
    recent_blog_section = %(<section class="recent-blog content-wrap"><h2>Bài viết mới nhất</h2><div class="blog-carousel" data-blog-carousel><button class="blog-carousel-button blog-carousel-prev" type="button" aria-label="Bài viết trước" data-carousel-prev>‹</button><div class="blog-grid" data-carousel-track>#{recent_cards}</div><button class="blog-carousel-button blog-carousel-next" type="button" aria-label="Bài viết tiếp theo" data-carousel-next>›</button></div></section>)
  else
    recent_blog_section = ''
  end
  html = <<~HTML
    <!doctype html>
    <html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>#{esc(data['title'])}</title><meta name="description" content="#{esc(data['description'])}">
    <meta name="robots" content="index, follow, max-snippet:-1, max-video-preview:-1, max-image-preview:large">
    <link rel="canonical" href="#{canonical}">
    <meta name="theme-color" content="#0786bd"><link rel="icon" href="/assets/favicon-32x32.png">
    <meta property="og:locale" content="vi_VN"><meta property="og:type" content="#{published_time ? 'article' : 'website'}"><meta property="og:title" content="#{esc(data['title'])}"><meta property="og:description" content="#{esc(data['description'])}"><meta property="og:url" content="#{canonical}"><meta property="og:site_name" content="Kuwin"><meta property="og:image" content="#{featured_url}"><meta property="og:image:secure_url" content="#{featured_url}"><meta property="og:image:alt" content="#{esc(featured_alt)}"><meta property="og:image:type" content="image/webp">#{date_meta}
    <meta name="twitter:card" content="summary_large_image"><meta name="twitter:title" content="#{esc(data['title'])}"><meta name="twitter:description" content="#{esc(data['description'])}"><meta name="twitter:image" content="#{featured_url}">
    #{page[:slug].empty? ? '<link rel="preload" as="image" href="/assets/kunwin-banner.webp" fetchpriority="high">' : ''}
    <link rel="stylesheet" href="/assets/css/site.css"><script src="/assets/js/site.js" defer></script></head>
    <body class="#{page[:listing] ? 'blog-listing-page' : ''}">#{HEADER}#{hero}#{breadcrumb}<main class="content-wrap #{blog_sidebar.empty? ? '' : 'blog-article-layout'}"><article class="article">#{article_content}#{faq_html.empty? ? '' : '<section class="faq"><h2 id="'+esc(faq_title_id)+'">'+esc(faq_title)+'</h2>'+faq_html+'</section>'}</article>#{blog_sidebar}</main>#{recent_blog_section}#{FOOTER}
    #{faq_items.empty? ? '' : '<script type="application/ld+json">'+JSON.generate({'@context'=>'https://schema.org','@type'=>'FAQPage','mainEntity'=>faq_items.map{|q|{'@type'=>'Question','name'=>q['q'],'acceptedAnswer'=>{'@type'=>'Answer','text'=>q['a']}}}})+'</script>'}
    </body></html>
  HTML
  # Keep root-page assets relative for file-based previews; nested route pages
  # use parent-relative assets so both file previews and trailing-slash URLs work.
  flat_html = html.gsub('href="/assets/', 'href="assets/').gsub('src="/assets/', 'src="assets/')
  File.write(File.join(ROOT, page[:file]), flat_html)
  if page[:trailing_slash]
    route_dir = File.join(ROOT, page[:slug])
    FileUtils.mkdir_p(route_dir)
    route_html = html.gsub('href="/assets/', 'href="../assets/').gsub('src="/assets/', 'src="../assets/')
    File.write(File.join(route_dir, 'index.html'), route_html)
  elsif !page[:slug].empty?
    route_dir = File.join(ROOT, page[:slug])
    route_index = File.join(route_dir, 'index.html')
    # Avoid a same-named directory: many hosts auto-redirect /slug to /slug/,
    # which would conflict with the canonical no-trailing-slash URL.
    if File.file?(route_index)
      File.delete(route_index)
      Dir.rmdir(route_dir) if Dir.exist?(route_dir) && Dir.empty?(route_dir)
    end
  end
end

FileUtils.mkdir_p(File.join(ROOT, 'templates'))
File.write(File.join(ROOT, 'templates/header.html'), HEADER)
File.write(File.join(ROOT, 'templates/footer.html'), FOOTER)
urls = PAGES.map do |p|
  lastmod = p[:modified_at] ? "<lastmod>#{p[:modified_at]}</lastmod>" : ''
  "  <url><loc>https://kuwingame.co.com#{page_path(p)}</loc>#{lastmod}<changefreq>weekly</changefreq><priority>#{p[:slug].empty? ? '1.0' : '0.8'}</priority></url>"
end.join("\n")
File.write(File.join(ROOT, 'sitemap.xml'), "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n#{urls}\n</urlset>\n")
File.write(File.join(ROOT, 'robots.txt'), "User-agent: *\nAllow: /\nSitemap: https://kuwingame.co.com/sitemap.xml\n")
puts "Generated #{PAGES.length} pages from the original DOCX articles."
