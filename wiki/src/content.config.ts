import { defineCollection } from 'astro:content';
import { z } from 'astro/zod';
import { docsLoader } from '@astrojs/starlight/loaders';
import { docsSchema } from '@astrojs/starlight/schema';

export const collections = {
	docs: defineCollection({
		loader: docsLoader(),
		schema: docsSchema({
			extend: z.object({
				// Engine files a page explains, checked by game_core's wiki_sync.
				sources: z.array(z.string()).default([]),
				// The short answer shown below the title.
				summary: z.string().optional(),
				// Words players may search for that the text does not use.
				keywords: z.string().optional(),
			}),
		}),
	}),
};
