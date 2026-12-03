import { defineConfig } from 'astro/config';

export default defineConfig({
	// Used for canonical links and the share preview.
	site: process.env.LANDING_URL || 'https://pckaiser.com',
});
