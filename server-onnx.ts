import * as ort from "onnxruntime-node";
void ort;
Bun.serve({ port: Number(process.env.PORT ?? 3000), fetch: () => new Response("ok") });
