import { cpus } from "node:os";

const port = Number(process.env.AJERNI_LOCAL_API_PORT ?? 3000);
if (!Number.isInteger(port) || port < 1024 || port > 65535)
  throw new Error("Invalid local API port");
const base = `http://127.0.0.1:${port}/api/v1/`;
const paths = [
  "health",
  "properties?limit=20",
  "properties?purpose=rent&city=Amman&maxPriceJod=350",
];
const results = [];
for (const path of paths) {
  const durations = [];
  let errors = 0;
  for (let i = -5; i < 100; i++) {
    const start = performance.now();
    try {
      const response = await fetch(base + path, {
        redirect: "error",
        signal: AbortSignal.timeout(5000),
      });
      const data = await response.json();
      if (!response.ok || (path !== "health" && !data.items?.length)) {
        throw new Error("Unhealthy API or missing seed data");
      }
    } catch {
      errors++;
      if (i < 0) throw new Error("Check the local API and demo inventory");
    }
    if (i >= 0) durations.push(performance.now() - start);
  }
  durations.sort((a, b) => a - b);
  const ms = (percentile) => Number(durations[percentile - 1].toFixed(2));
  results.push({
    path,
    errors,
    p50: ms(50),
    p95: ms(95),
    p99: ms(99),
    requestsPerSecond: Number(
      (100000 / durations.reduce((a, b) => a + b)).toFixed(2),
    ),
  });
  if (errors) process.exitCode = 1;
}
console.log(
  JSON.stringify(
    { cpu: cpus()[0].model, node: process.version, results },
    null,
    2,
  ),
);
