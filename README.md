# The Only Bacon

Juego de acción y escape en Godot 4.7. En La Fogata, el Bodegón de Huevos y la Cocina del Desayuno, Tocino puede ganar al encontrar la salida o vencer a todos los enemigos. Los niveles empiezan con 60, 120 y 240 segundos, respectivamente.

## Controles

| Acción | Tecla |
| --- | --- |
| Moverse | WASD o flechas |
| Correr | Shift |
| Lanzar objeto recogido | Espacio o J |
| Cambiar entre lata y cacerola | Q |
| Subirse a una caja de huevos o saltar sobre un charco de aceite | K |
| Esquivar ataques | L |
| Ocultarse en una zona oscura | Mantener H |
| Colocar una antorcha en la Cocina | F |
| Pausa | Esc |

Cada recogida de latas o cacerolas da entre 1 y 3 unidades. Cada lanzamiento gasta una. El autoapuntado elige al enemigo más cercano a la vista, hasta 1 200 unidades de distancia. La probabilidad de seguirlo es del 50 % en los dos primeros niveles y del 70 % en la Cocina. Si el tiro se guía, anticipa el movimiento del objetivo. Un acierto quita 50 puntos de vida. El 10 % de los aciertos son críticos y quitan 100. La mantequilla restaura hasta 25 puntos de vida y el reloj agrega 10 segundos.

Tlacua marca su embestida en el suelo, puede alargarla si se queda atrás y embiste durante un máximo de 1,5 segundos. Se detiene medio segundo al terminarla. Si Tocino se queda escondido cerca durante cinco segundos, Tlacua lo descubre. Cada nivel comienza en un refugio que protege a Tocino hasta que sale. Los enemigos tienen 500, 1 000 y 2 000 puntos de vida según el nivel, divididos en cuatro barras apiladas. En los niveles 2 y 3, recuperan vida poco a poco tras cuatro segundos sin recibir daño.

Pulsa K hacia una caja de huevos cercana para subirte. Tocino está fuera del alcance de los enemigos mientras permanece encima. Camina por el borde o vuelve a saltar para bajar.

Cada intento cambia la posición del refugio inicial y abre uno de cinco huecos estrechos en el perímetro. El juego recuerda la última salida de cada nivel para abrir otra al reiniciar o volver a abrir el juego. La Fogata y el Bodegón pueden abrir la salida en distintos lados del recinto. En la Cocina, las cinco aberturas quedan junto al drenaje. Cuache patrulla la abertura activa y lanza sartenes curvas. Las marcas en el suelo muestran la trayectoria y el punto de caída antes del lanzamiento. Las paredes frenan las sartenes. Su zona de vigilancia y alcance son mayores en la Cocina.

La Fogata agrupa las provisiones y mesas alrededor de los claros del campamento. En el Bodegón, los carriles enlazan las tarimas de huevos y las mesas de clasificación. La Cocina tiene islas de preparación, fogones y un carril de servicio hacia el drenaje.

En el nivel 2, el mapa se revela al explorar. En el nivel 3, Tocino lleva un cerillo encendido que ilumina su entorno inmediato. Su alcance se reduce al entrar al drenaje. Recoge antorchas y pulsa F para dejar luz en el camino durante el resto del intento. Cada 15 segundos se oyen truenos y la cocina parpadea tres veces en 1,5 segundos.

En el Bodegón aparece la primera pasarela frágil. Al pisarla se sacude y se agrieta antes de caer. Si te quedas sobre el hueco, pierdes vida. Cerca de la salida de la Cocina se atraviesa un drenaje más oscuro, con otras pasarelas y rejillas que se iluminan antes de soltar vapor. La fogata y el aceite caliente también causan daño. Los charcos lanzados por Tlacua se disipan, mientras que los del escenario duran toda la partida.

## Editar los mapas

Abre `nivel_1.tscn`, `nivel_2.tscn` o `nivel_3.tscn` en el editor de Godot. Cada nivel tiene su propio árbol de nodos: `Pisos/PisoVisible` muestra el suelo, `Escenario` contiene los obstáculos, objetos, escondites y refugio, y `Limites` contiene las colisiones de los bordes. Tocino, Tlacua y Cuache están completos dentro de los niveles, con sus sprites y colisiones editables. Las escenas individuales de personajes y proyectiles también muestran sus sprites en el editor. Puedes mover o editar estos nodos directamente; el script solo controla la lógica durante la partida. La oscuridad de los niveles 2 y 3 se aplica al ejecutar el juego, así que el mapa queda visible al editarlo. Los objetos recogibles flotan y pulsan para distinguirlos. Las latas, cacerolas, mantequillas y relojes reaparecen después de cinco segundos, un tiempo ajustable en el inspector. Las antorchas se recogen una vez por intento.

## Ejecutar

Abre `project.godot` con Godot 4.7 y ejecuta el proyecto. La escena inicial es `menu.tscn`.

## Comprobación rápida

```sh
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --script res://tests/route_check.gd
godot --headless --path . --script res://tests/pickups.gd
godot --headless --path . --script res://tests/cuache_attack.gd
godot --headless --path . --script res://tests/enemy_roles.gd
godot --headless --path . --script res://tests/hazards.gd
```

Las pruebas comprueban las escenas, las salidas y sus aberturas, las rutas hacia todos los objetos, la recogida real mediante colisiones, los papeles de los enemigos, la seguridad del refugio inicial y las mecánicas de inventario, curación, tiempo, salto, esquiva, ocultamiento, proyectiles, aceite y pausa.
