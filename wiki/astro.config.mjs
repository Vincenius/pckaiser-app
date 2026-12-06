import { defineConfig } from 'astro/config';
import { unified } from '@astrojs/markdown-remark';
import starlight from '@astrojs/starlight';
import starlightLinksValidator from 'starlight-links-validator';
import rehypeKatex from 'rehype-katex';
import remarkMath from 'remark-math';

const group = (label, en, slugs) => ({
	label,
	translations: { en },
	items: slugs.map((slug) => ({ slug })),
});

process.env.PUBLIC_BUILD_ID ??= String(Date.now());

export default defineConfig({
	// Used for the sitemap and canonical links.
	site: process.env.WIKI_URL ?? 'https://wiki.pckaiser.com',
	markdown: {
		processor: unified({ remarkPlugins: [remarkMath], rehypePlugins: [rehypeKatex] }),
	},
	integrations: [
		starlight({
			title: 'PCKaiser Wiki',
			logo: { src: './src/assets/logo.png' },
			favicon: '/favicon.png',
			defaultLocale: 'root',
			locales: {
				root: { label: 'Deutsch', lang: 'de' },
				en: { label: 'English', lang: 'en' },
			},
			social: [
				{ icon: 'discord', label: 'Discord', href: 'https://discord.gg/XHf8xxkM4a' },
				{ icon: 'github', label: 'GitHub', href: 'https://github.com/Vincenius/pckaiser-app' },
			],
			components: {
				Footer: './src/components/Footer.astro',
				PageTitle: './src/components/PageTitle.astro',
				TableOfContents: './src/components/SidebarToc.astro',
				ThemeSelect: './src/components/ThemeToggle.astro',
			},
			customCss: ['katex/dist/katex.min.css', './src/styles/wiki.css'],
			plugins: [starlightLinksValidator()],
			sidebar: [
				group('Einstieg', 'Getting started', ['start', 'faq', 'calculator', 'rulesets']),
				group('Grundlagen', 'Basics', ['turn', 'map', 'visibility']),
				group('Reich', 'Realm', ['popularity', 'moves', 'food', 'economy', 'titles', 'religion']),
				group('Krieg', 'War', ['troops', 'war', 'combat', 'war-end', 'plunder']),
				group('Dynastie', 'Dynasty', ['dynasty', 'emperor']),
				group('Politik', 'Politics', ['espionage', 'transfers']),
				group('Gefahren', 'Dangers', ['collapse', 'disasters']),
				group('Mitspieler', 'Players', ['ai', 'online', 'achievements']),
				group('Versionen', 'Versions', ['versions']),
			],
		}),
	],
});
