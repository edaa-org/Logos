# EDA² Logos

All logos of EDA² can be created in a GitHub Action pipeline using Inkscape and other tools to produce SVG and PNG
images.

**How does it work?**
1. Draw logos with a Python script and emit SVG files.
2. Convert texts to paths and fit the canvas to the drawing using Inkscape.
3. Optimize SVG images using svgo.

**Local run:** `./run.sh` executes all steps; the results are in `work/optimized/`. `./run.sh --help` lists the single
steps.

## Color Palette


## Dependencies

* Application
  * Inkscape
  * curl
* Font
  * [Teko](https://github.com/google/fonts/tree/main/ofl/teko) (downloaded by `./run.sh --font`)
* Python
  * svgwrite (Jan 2021: maintenance end; Mar. 2022: only bugfixes; Aug. 2024: archived)
* NodeJS/NPM:
  * svgo - SVG Optimizer
