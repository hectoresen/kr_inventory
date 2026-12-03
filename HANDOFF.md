# HANDOFF — Evolución funcional de KR Inventory

**Estado: WIP, no listo para producción.** Documento temporal de traspaso, 3 de diciembre de 2026.

## 1. Misión y contexto

Kiroshi es un servidor de roleplay de Cyberpunk 2077 sobre Open77 y OPX. Su repositorio principal es [Kiroshi-server](https://github.com/hectoresen/Kiroshi-server), con el servidor actual en `open77_framework_server/`. El recurso que estamos evolucionando es [kr_inventory](https://github.com/hectoresen/kr_inventory), derivado de OPX Inventory. Trabaja **en este repositorio y en la rama existente `enhancement/inventory`**, no en una nueva rama ni directamente en main.

El usuario quiere alcanzar la amplitud funcional del inventario de [Open2077/light-rp](https://github.com/Open2077/light-rp): arte de objetos, acciones, controles, accesos rápidos, stacks, ropa, suelo, almacenamiento, vehículos y armamento. Le gusta cómo funciona ese inventario, **no quiere copiar su estética**. Mantener el diseño azul/cian actual de KR, su NativeUI (RmlUi/Lua), su compatibilidad OPX y los datos de los personajes. No sustituir el recurso por el gamemode LightRP ni migrar a React sin aprobación. El usuario informa que los desarrolladores de LightRP compartieron el código con la comunidad para reutilizarlo/adaptarlo; comprobar licencias y atribución de código y, por separado, derechos de distribución de imágenes.

## 2. Instrucciones obligatorias para el agente

- **No asumas nada.** Contrasta cada contrato/API con el código real, la documentación y las versiones instaladas. Si una decisión de gameplay, arquitectura, seguridad, migración o diseño no está resuelta, explica opciones y consecuencias y pregunta al usuario antes de aplicarla. Un supuesto no es una decisión aprobada.
- No crear workflows, GitHub Actions, CI ni automatizaciones de PR. No abrir PR, mergear, desplegar ni tocar main. Pruebas exclusivamente manuales/locales.
- Trabajar en commits pequeños, mantener el estado de trabajo del usuario y no revertir cambios ajenos. Si hay divergencias o conflictos que requieren decidir entre comportamientos, preguntar. No actualizar el pin/recurso del servidor principal sin autorización.
- Conservar exports/eventos OPX y el proveedor inventory de opx_core, contratos de registro de items/usables, identidad de instancias, metadata, seriales y munición. El servidor sigue siendo la autoridad sobre items, cantidades, peso, acceso y equipamiento. No inventar exports nativos ni modificar otros recursos indiscriminadamente.
- No ejecutar migraciones sobre la base de datos real ni activar funciones experimentales en producción. Usar una copia de pruebas y acordar backup/rollback.
- Ejecutar todo lo que sea posible en el entorno local; pedir al usuario las pruebas dentro del juego que no puedas ejecutar tú, indicando pasos, resultados esperados y logs concretos. No declarar una función validada por compilar o por pasar mocks.

## 3. Dónde empezar

- [Rama de trabajo](https://github.com/hectoresen/kr_inventory/tree/enhancement/inventory).
- [Comparativa con main](https://github.com/hectoresen/kr_inventory/compare/main...enhancement/inventory).
- **[Documento técnico principal: docs/inventory-enhancement.md](docs/inventory-enhancement.md)**: inventario de capacidades, referencias a upstream fijadas al commit `9c72ef02bc56419528e9f8c3f1ecf4b64ac4e8cc`, decisiones provisionales, extracción de arte, diseño de integraciones, riesgos y checklist local. Léelo completo antes de escribir código.
- [README.md](README.md), [open77.lua](open77.lua), [config.lua](config.lua), [types.lua](types.lua): funcionamiento original, manifest, configuración y contrato público.

El punto de partida de la rama fue main en `658ce5ccf6b9773e5e6eb0dd932d34b9fb34ad04`; el último commit de trabajo anterior a este HANDOFF fue `a3a05ef510add491c592d3d7ba67776066f2f93f` (47 commits por delante, 0 por detrás al comprobarlo). Verifica el estado real al comenzar. Si ya tienes el repo local, no lo clones otra vez; comprueba los cambios no guardados antes de cambiar de rama.

```bash
git status --short
git fetch origin
git switch enhancement/inventory
git log -5 --oneline
git diff origin/main...HEAD --stat
```

Si la rama todavía no existe localmente, usa `git switch --track origin/enhancement/inventory`. Si hay cambios locales o divergencia, no fuerces checkout/reset.

## 4. Qué existe y qué hizo el agente anterior

| Área | Trabajo subido | Estado real |
|---|---|---|
| Inventario original | Grid de 40 slots, drag/swap y ordenación local, ventana movible, detalles, acciones OPX, idiomas y persistencia KVP. | Base previa; no sustituirla. |
| Arte | [tools/crop_item_icons.py](tools/crop_item_icons.py) recorta un atlas exportado por WolvenKit usando un mapa explícito item ID → parte. [grid.lua](client/modules/grid.lua) y RML/RCSS admiten PNG local en casilla, detalle y drag, con pictograma alternativo. | `Config.itemArt = false`. Sin arte real empaquetado ni prueba de renderizado; firma PNG no garantiza decodificación. |
| UX | Buscador por etiqueta/ID, mayúsculas y acentos EN/ES; doble clic para uso/equip; clic derecho selecciona el panel de acciones existente; guard contra repetición. | Código implementado; no validado en juego. Arrastre bloqueado durante el filtro para evitar destinos invisibles. Clic derecho no abre aún un popup independiente. |
| Almacenes | [stash_grid.lua](client/modules/stash_grid.lua), [stash.rml](ui/stash.rml), [stash.rcss](ui/stash.rcss). Dos paneles, cantidades 1/mitad/todo/±, depósito y retirada vía put/take. Respuesta correlacionada con requestId, sin cambio optimista ni reenvío automático. | `Config.visualStash = false`. Menú OPX original como fallback; no es aún una pantalla unificada de todos los contenedores ni soporta drag entre ellos. |
| Hotbar | Cinco asignaciones locales por personaje, persistencia KVP, referencias a item/instancia, uso/equip sobre snapshot vigente. | `Config.hotbar = false`. Solo funciona con inventario abierto; no activa teclas globales/HUD. |
| Stacks | [tools/prototypes/stack_partitions.lua](tools/prototypes/stack_partitions.lua): modelo puro de particiones con IDs estables, split/merge y conservación de cantidades. | Prototipo fuera del manifest, **no implementado en runtime**, sin migración. |
| Ropa, suelo, maleteros, armamento | Investigación de módulos de LightRP y diseño de adaptación a OPX en documento técnico. | No implementados; dependen de contratos reales y decisiones pendientes. |

Pruebas añadidas: [grid_spec.lua](tests/grid_spec.lua), [stash_grid_spec.lua](tests/stash_grid_spec.lua), [stack_partitions_spec.lua](tests/stack_partitions_spec.lua), [syntax_spec.lua](tests/syntax_spec.lua) y [test_crop_item_icons.py](tools/tests/test_crop_item_icons.py). El agente anterior informó de smoke assertions directas del prototipo en Lua 5.4, no de una ejecución de Busted completa. No hay evidencia de validación en el juego ni de extracción real de iconos. Reproducir todas las pruebas localmente y registrar los resultados, no asumir que pasan.

## 5. Orden de ejecución recomendado

### Fase A — Reproducir y corregir la base

1. Identifica la ubicación real del recurso que se edita/versiona y del runtime que lo consume. Comprueba que `kr_inventory` está registrado como proveedor correcto y no coexiste con un segundo proveedor de inventario. Audita versiones de Open77, opx_core, opx_menu, opx_dialog, open77_weapons y las integraciones opcionales. No asumir rutas ni valores del runtime.
2. Lee el diff completo, ejecuta las pruebas manualmente desde la raíz:
   ```bash
   python -m unittest discover -s tools/tests -p 'test_*.py'
   busted tests
   ```
   Python requiere Pillow; Lua requiere una versión compatible con el recurso y Busted. Instalar solo herramientas de desarrollo si es necesario. No crear CI.
3. Prueba en servidor de desarrollo con flags desactivados y luego uno por uno activados. Corrige cualquier regresión antes de sumar funciones. Comprueba teclado/foco, reconexión, arrastre, filtrado, acciones, datos persistidos, localización y fallback.
4. Prueba un icono original: localizar los atlas `.inkatlas` y `.xbm` en la instalación local, exportar con WolvenKit, mapear una parte real, recortar y colocar el PNG correspondiente al item registrado en `ui/item-icons/`. Confirmar que el archivo se descarga y renderiza en NativeUI, además de la alternativa sin imagen. LightRP mezcla arte: ropa extraída de atlas, armas importadas y consumibles ilustrados; no asumir que todo procede del juego. Ver instrucciones en el documento técnico.
5. Validar transferencias con dos jugadores/visores, rechazo por capacidad, distancia, instancia única, arma equipada y su munición, cierre y reapertura, timeout, eventos retrasados, cambio de personaje y reconexión. Probar hotbar con asignación, reordenación, item desaparecido y restauración por personaje.

### Fase B — Completar controles y equipamiento funcional

- Popup contextual real, cantidades y transferencias rápidas por arrastre / Shift+clic entre paneles; vistas de inventarios unificadas conservando el estilo KR. No dar por hecho que el documento RML admite todos los eventos en la versión instalada.
- Hotbar 1–5 fuera del inventario, en coordinación con el HUD, con activación autorizada sobre datos vigentes y bloqueo durante chat, pausa, creador, muerte o cambio de personaje. Confirmar teclas y semántica de persistencia con el usuario antes de introducir conflictos.
- Panel de armas y munición (serial, arma equipada, cargador y reserva si existen en las APIs verificadas), granadas si el runtime realmente lo soporta; mostrar efectos reales de consumibles (hambre/sed/salud) según el recurso que los registra, sin inventar efectos ni ejecutar lógica de gameplay en el cliente.

### Fase C — Modelo persistente real de stacks

OPX almacena una fila MySQL por contenedor en `opx_inventories`: JSON con `stacks[item] = cantidad` e `instances[id] = {item, meta}`. Un item stackable ocupa una única fila/slot lógico; los slots visuales actuales no son autoritativos. Estudia [server/inventory.lua](server/inventory.lua), [server/storage.lua](server/storage.lua), [server/weapons.lua](server/weapons.lua) y los consumidores de exports. El prototipo no resuelve la migración. Antes de implementar, presenta al usuario una propuesta con fuente de verdad, IDs de stack, capacidad/maxStack, persistencia de posición, compatibilidad y rollback. Después implementa y prueba split, merge, transferencias parciales y totales, conteos públicos, consumo de munición, metadatos, concurrencia, restauración y fallos a mitad de persistencia. No inventar stacks visuales que no existan en servidor.

### Fase D — Ropa y conjuntos

Revisar el sistema actual de personajes/biometric y comprobar `open77_appearance` y sus commits/eventos antes de usarlo. Adaptar conceptos de LightRP: ropa individual, slots equipados, outfits, quitar/poner/ocultar/mostrar. Mantener una única autoridad de apariencia y una única autoridad de propiedad; reservar capacidad y reconciliar resultado asíncrono para que no se pierda ni duplique ropa. Preguntar por reglas de prendas iniciales, capas, familias de cuerpo, conjuntos y persistencia si no están definidas.

### Fase E — Suelo y maleteros

El actual botón Destruir es irreversible. No convertirlo en soltar silenciosamente. Implementar un flujo explícito de objetos recuperables en suelo, con identificación, propiedad/acceso, posición/routing y política de expiración/persistencia acordada. Maleteros: verificar proveedor de llaves/vehículos/ownership, bloqueo, distancia, identidad estable del vehículo persistente y ciclo de vida. Revocar acceso cuando cambie bloqueo, distancia o entidad. Reutilizar el servicio de transferencias y no la seguridad incompleta de un stash genérico. Probar con dos jugadores y reinicios.

## 6. Riesgos conocidos que hay que resolver antes de producción

- `Stash.near` del legado permite actuar si no puede leer posición. Los nuevos proveedores deben fallar cerrados y comprobar permisos, distancia y sesión también después de operaciones que ceden ejecución.
- `stashClose` no identifica la sesión. Auditar cierre/apertura cruzados y snapshots tardíos. El nuevo requestId correlaciona respuestas: no es un mecanismo de idempotencia/anti-replay ni una garantía transaccional.
- Los guardados de contenedores son diferidos e independientes. Un crash entre dos guardados puede generar inconsistencias. No prometer transferencias atómicas durables hasta resolverlo.
- La hotbar local no sincroniza entre dispositivos y no reserva objetos. Verificar activación global sin disparar acciones de armas o de otros menús.
- Arte y layout nativos, búsqueda/eventos y nuevo modelo de almacenes están sin validar en el cliente real. La rama no debe desplegarse tal cual.
- Comprobar licencia/atribución antes de distribuir arte o código reutilizado. No copiar automáticamente dependencias propias del gamemode upstream.

## 7. Definición de terminado y limpieza

La tarea termina cuando el usuario confirma que se alcanza la equivalencia funcional acordada, con estética KR, compatibilidad OPX, persistencia segura y las pruebas locales y dentro del juego realizadas. Informar de evidencias, fallos pendientes, decisiones aprobadas y cualquier limitación. Si necesitas una decisión o una prueba que solo puede aportar el usuario, pregúntale con el contexto mínimo y pasos exactos; no decidas por él ni marques la tarea como cerrada.

**Limpieza obligatoria al finalizar y después de la aceptación del usuario:** trasladar al README o documentación permanente solo los contratos, configuración, instrucciones de instalación/migración y pruebas que deban mantenerse. Eliminar este `HANDOFF.md`, `docs/inventory-enhancement.md` y otros documentos temporales de esta tarea que se hayan creado, junto con prototipos descartados y artefactos de pruebas que ya no sean necesarios. No eliminar documentación preexistente, licencias, atribuciones, herramientas útiles ni pruebas permanentes. Mantener los temporales mientras exista trabajo pendiente. No hacer merge ni PR automáticamente, ni siquiera al terminar: el usuario decide el siguiente paso.

**Primera respuesta del agente:** confirma qué repositorio/rama/entorno has encontrado, qué has podido comprobar, qué pruebas vas a ejecutar primero y qué dudas reales bloquean el siguiente paso. Después continúa desde el estado verificado, no reinicies la implementación.
