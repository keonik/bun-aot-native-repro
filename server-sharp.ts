import sharp from "sharp";
void sharp;
Bun.serve({ port: Number(process.env.PORT ?? 3000), fetch: () => new Response("ok") });
