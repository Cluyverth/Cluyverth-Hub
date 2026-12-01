import { defineConfig } from 'astro/config';
import { unified } from '@astrojs/markdown-remark';

export default defineConfig({
  site: 'https://cluyverth.com',
  vite: {
    build: {
      // Emit Astro's client scripts as files for script-src 'self'.
      assetsInlineLimit: (filePath) => filePath.endsWith('.js') ? false : undefined,
    },
  },
  output: 'static',
  trailingSlash: 'always',
  devToolbar: { enabled: false },
  markdown: {
    processor: unified(),
    shikiConfig: { themes: { light: 'github-light', dark: 'github-dark' }, defaultColor: false },
  },
});
