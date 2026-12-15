document.addEventListener('DOMContentLoaded', () => {
  const currentPath = window.location.pathname.replace(/index\.html$/, '').replace(/\/$/, '') || '/';
  const currentFile = currentPath.split('/').pop();
  document.querySelectorAll('.main-nav a').forEach((link) => {
    const target = new URL(link.href, window.location.href);
    const targetPath = target.pathname.replace(/\/$/, '') || '/';
    const isHome = targetPath === '/' && (currentPath === '/' || currentFile === 'index.html');
    if (isHome || (targetPath !== '/' && (targetPath === currentPath || targetPath.endsWith('/' + currentFile)))) {
      link.setAttribute('aria-current', 'page');
    }
  });

  document.addEventListener('click', (event) => {
    const toggle = event.target.closest('.menu-toggle');
    if (toggle) {
      const nav = document.getElementById(toggle.getAttribute('aria-controls'));
      if (!nav) return;
      const open = toggle.getAttribute('aria-expanded') === 'true';
      toggle.setAttribute('aria-expanded', String(!open));
      toggle.setAttribute('aria-label', open ? 'Mở menu' : 'Đóng menu');
      nav.classList.toggle('is-open', !open);
      return;
    }
    if (event.target.closest('.main-nav a')) {
      const nav = document.querySelector('.main-nav');
      const button = document.querySelector('.menu-toggle');
      nav?.classList.remove('is-open');
      button?.setAttribute('aria-expanded', 'false');
      button?.setAttribute('aria-label', 'Mở menu');
    }
  });

  document.querySelectorAll('[data-blog-carousel]').forEach((carousel) => {
    const track = carousel.querySelector('[data-carousel-track]');
    const previous = carousel.querySelector('[data-carousel-prev]');
    const next = carousel.querySelector('[data-carousel-next]');
    if (!track || !previous || !next) return;
    const step = () => {
      const card = track.querySelector('.blog-card');
      return card ? card.getBoundingClientRect().width + parseFloat(getComputedStyle(track).columnGap || 0) : track.clientWidth;
    };
    previous.addEventListener('click', () => track.scrollBy({ left: -step(), behavior: 'smooth' }));
    next.addEventListener('click', () => track.scrollBy({ left: step(), behavior: 'smooth' }));
  });
});
