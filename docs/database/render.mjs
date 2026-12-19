// Tool dependencies are isolated from application packages. See README.
import { createRequire } from "node:module";
import { readFileSync, writeFileSync, mkdirSync, readdirSync } from "node:fs";
import { resolve } from "node:path";
import { execFileSync } from "node:child_process";
const tools = createRequire(resolve(".ajerni-tools/erd/package.json"));
const { launch } = tools("puppeteer-core");
const { PDFDocument } = createRequire(resolve("backend/package.json"))(
  "pdf-lib",
);
const revision = execFileSync("git", ["rev-parse", "--short", "HEAD"], {
  encoding: "utf8",
}).trim();
const output = process.env.AJERNI_V3_ATLAS === "1"
  ? "ajerni documents/V3 Overhaul/04 Database/"
  : "ajerni documents/11 - Diagrams/";
mkdirSync(output, { recursive: true });
const browser = await launch({
  headless: true,
  executablePath:
    process.env.AJERNI_DIAGRAM_BROWSER ||
    "C:/Program Files/BraveSoftware/Brave-Browser/Application/brave.exe",
});
try {
  const page = await browser.newPage();
  await page.setOfflineMode(true);
  await page.setContent(
    "<style>@page{margin:0}*{box-sizing:border-box}body{margin:0;font:16px Arial;color:#173d33}article{padding:30px 45px 0}header,footer{display:flex;align-items:center;justify-content:space-between;color:#316b59}header{font-size:16px;letter-spacing:2px;text-transform:uppercase}h1{margin:12px 0 0;font-size:32px}section{display:grid;place-items:center;}footer{border-top:1px solid #c2d9cc;padding-top:12px;font-size:14px}svg{display:block}</style><article><header><b>Ajerni / GP1</b><span></span></header><h1></h1><section></section><footer><b></b><span></span></footer></article>",
  );
  await page.addScriptTag({
    path: resolve(".ajerni-tools/erd/node_modules/mermaid/dist/mermaid.min.js"),
  });
  await page.evaluate(() =>
    mermaid.initialize({
      startOnLoad: false,
      securityLevel: "strict",
      theme: "base",
      fontFamily: "Arial",
      themeVariables: {
        primaryColor: "#e5f2eb",
        primaryBorderColor: "#2c6857",
        lineColor: "#4c7468",
        secondaryColor: "#faf2df",
        tertiaryColor: "#f5f8f7",
        primaryTextColor: "#173d33",
        edgeLabelBackground: "#ffffff",
      },
      flowchart: {
        htmlLabels: false,
        curve: "linear",
        nodeSpacing: 25,
        rankSpacing: 40,
      },
      er: {
        layoutDirection: "TB",
        entityPadding: 10,
        nodeSpacing: 50,
        rankSpacing: 90,
      },
    }),
  );
  const groups = process.argv.slice(2);
  for (const kind of groups.length ? groups : ["database", "architecture"]) {
    if (!["database", "architecture"].includes(kind))
      throw Error("Unknown diagram group");
    const dir = "docs/" + kind + "/";
    const bundle = await PDFDocument.create();
    const dest = output + kind + "/";
    mkdirSync(dest, { recursive: true });
    const stamp =
      kind === "database"
        ? readFileSync(dir + "database-overview.md", "utf8")
            .split("\n")[2]
            .replaceAll("*", "")
        : "Engineering view · See docs/architecture for scope and sources";
    for (const file of readdirSync(dir)
      .filter((f) => f.endsWith(".mmd"))
      .sort()) {
      const source = readFileSync(dir + file, "utf8").replaceAll("\r\n", "\n");
      const name = file.slice(0, -4);
      const title = name
        .replace(/^\d+-/, "")
        .replaceAll("-", " ")
        .replace(/\b\w/g, (s) => s.toUpperCase())
        .replace(/\b(Erd|Qr|Pdf|Ci|Api|Nestjs|Gp1|GitHub)\b/g, (s) =>
          s === "Nestjs" ? "NestJS" : s.toUpperCase(),
        );
      console.log(kind, file);
      const { width, height, svg } = await page.evaluate(
        async ({ source, title, kind, name, stamp, revision }) => {
          const area = document.querySelector("section");
          area.replaceChildren();
          await mermaid.parse(source);
          const { svg } = await mermaid.render("graph", source);
          area.innerHTML = svg;
          const graph = area.querySelector("svg");
          const { width: w, height: h } = graph.viewBox.baseVal;
          if (!(w > 0 && h > 0)) throw Error("Invalid viewBox");
          const width = Math.ceil(Math.max(w + 130, w >= h ? 1123 : 794));
          const height = Math.ceil(Math.max(h + 225, w >= h ? 794 : 1123));
          document.querySelector("article").style.width = width + "px";
          area.style.height = height - 160 + "px";
          document.querySelector("header span").textContent =
            kind + "  /  " + name;
          document.querySelector("h1").textContent = title;
          document.querySelector("footer b").textContent = stamp;
          document.querySelector("footer span").textContent =
            "Base " + revision + " + working files";
          graph.style.maxWidth = "none";
          const scale = Math.min((width - 130) / w, (height - 225) / h, 1.55);
          graph.setAttribute("width", w * scale + "px");
          graph.setAttribute("height", h * scale + "px");
          return {
            width,
            height,
            svg: new XMLSerializer().serializeToString(graph),
          };
        },
        { source, title, kind, name, stamp, revision },
      );
      writeFileSync(dest + name + ".svg", svg);
      const bytes = await page.pdf({
        width: width + "px",
        height: height + "px",
        printBackground: true,
      });
      const pdf = await PDFDocument.load(bytes);
      if (pdf.getPageCount() !== 1)
        throw Error("Unexpected page overflow: " + file);
      writeFileSync(dest + name + ".pdf", bytes);
      const [copy] = await bundle.copyPages(pdf, [0]);
      bundle.addPage(copy);
    }
    writeFileSync(
      output + "Ajerni - " + kind + " atlas.pdf",
      await bundle.save(),
    );
  }
} finally {
  await browser.close();
}
