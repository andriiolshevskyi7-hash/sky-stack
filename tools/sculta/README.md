# Models made in Sculta

The planes' shapes are written in Sculta-Pipe (https://github.com/wrong-nebula/sculta,
a headless 3D modelling CLI) and exported to `assets/models/*.glb`:

```sh
npx -y sculta-3d eval --no-strict --out assets/models/fighter.glb --render /tmp/fighter.png tools/sculta/fighter.sculta
```

Units are metres, Z up, the nose towards +x, the span along y. Each part's
`color(r, g, b)` only names the part (body, spinner, glass, propeller): the
game repaints it in `shaders/plane_paint.gdshader` (team colours, bands,
roundels) and turns the model nose-forward (`scripts/plane_meshes.gd`).
