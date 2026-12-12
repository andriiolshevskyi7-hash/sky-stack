# Гори Валдмарку та Корвену

Кадри з вільної камери Godot 4.7.2 у режимі Compatibility. Висота відраховується від поверхні під камерою. Усі команди запускаються з кореня проєкту. Щоб побачити керування камерою, приберіть `--fchide`.

## Корвен

![300 м, похмуро](north300.png)

![1000 м, день](north1000.png)

```sh
godot --rendering-method gl_compatibility --resolution 960x540 -- --freecam=63,15,300,-18,11 --fchide --fctime=4
godot --rendering-method gl_compatibility --resolution 960x540 -- --freecam=65,8.5,1000,-60,-22 --fchide --fctime=0
```

## Валдмарк

![300 м, день](south300.png)

![1000 м, світанок](south1000.png)

```sh
godot --rendering-method gl_compatibility --resolution 960x540 -- --freecam=69,85,300,-126,14 --fchide --fctime=0
godot --rendering-method gl_compatibility --resolution 960x540 -- --freecam=67,83,1000,-123,3 --fchide --fctime=1
```

Для повторного знімка додайте після `--` параметри `--shot=/tmp/view.png --frames=136`. Ресурси рельєфу вже готові. Після редагування позицій у `STAMP_SHOW` їх можна оновити командою `godot --headless --script res://tools/bake_valdmark.gd`.
