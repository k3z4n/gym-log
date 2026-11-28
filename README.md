# Gym Log · Ejercicios y rutinas offline

Aplicación Flutter en español con SQLite local. No usa servidor, cuenta, reconocimiento de imágenes ni servicios externos para llevar el entrenamiento.

## Ejercicios: lo que realizaste

La pestaña **Ejercicios** registra el nombre del ejercicio, grupo muscular, movimiento (Empujar, Jalar o Mixto), equipo utilizado y las series efectivas con carga opcional, repeticiones y fecha. Al crear un ejercicio se registra su primera serie; luego puedes seguir añadiendo series al mismo historial. Puedes corregir sus datos y editar o borrar las series.

Las máquinas admiten una foto opcional. El récord es el mayor peso realmente registrado, se muestra en el mosaico y en el detalle y se recalcula al editar o borrar series. Puedes registrar series sin carga externa o ingresar peso y lastre en kg o lb. Al añadir una serie, se sugiere una carga de partida basada en la serie más reciente del mismo ejercicio y equipo que alcanzó las repeticiones previstas. Los registros anteriores de 0 kg se conservan y puedes corregirlos manualmente.

En **Progreso**, el calendario marca los días de entrenamiento con una ilustración del grupo muscular. Al elegir un día puedes consultar sus series y el resumen de la semana. En **Ejercicio** puedes ver la evolución de la carga y las repeticiones por equipo.

### Máquinas compartidas

Las máquinas representan el equipo físico. Por ejemplo, **Polea multifunción** puede reunir **Jalón al pecho** y **Extensión de tríceps**, cada uno con sus propias series y récord.

- Crea o edita equipos desde el botón de categorías de la barra superior o desde el registro de un ejercicio.
- Elige la misma máquina en varios ejercicios para clasificarlos juntos.
- Activa **Agrupar por máquina** desde **Filtros** en Ejercicios. Los encabezados muestran una miniatura del equipo y el detalle muestra su foto principal. Las fotos de equipos fusionados se consultan desde **Ver fotos**.
- En el menú de una máquina usa **Unir con otra máquina** para corregir equipos duplicados. La unión conserva las identidades de los ejercicios, sus series, fotos e iconos y los elementos visuales de ambas máquinas.
- Puedes cambiar un ejercicio de máquina editándolo. Las fotos de ejercicios que ya estaban guardadas vuelven a mostrarse en su mosaico y detalle.
- Borrar una máquina deja sus ejercicios actuales como **Sin máquina** y conserva las series históricas bajo **Equipo eliminado**. Borrar un ejercicio elimina sus series y conserva las rutinas.

El récord global del equipo es el máximo registrado entre sus ejercicios; el récord individual de cada ejercicio permanece separado.

## Rutinas: lo que planeas hacer

Las rutinas son recomendaciones editables, independientes del historial real. Puedes crearlas sin máquinas o ejercicios registrados.

Incluyen nombre, día opcional, grupos musculares, enfoque Empujar/Jalar/Mixto y una lista ordenada de ejercicios con grupo, movimiento, icono, equipo sugerido opcional, series y repeticiones objetivo. **No prescriben peso.**

Hay tres plantillas locales para personalizar: Empujar (pecho/hombros/tríceps), Jalar (espalda/bíceps) y Piernas. No se añaden al historial hasta que registres lo realizado.

Desde una rutina, **Registrar lo realizado** permite reutilizar un historial coincidente o registrar el ejercicio en otra máquina. El equipo del plan es una sugerencia; eliges la máquina que realmente usaste. Borrar o editar un plan no modifica el historial.

## Exportar historial

- En Ejercicios, **Exportar historial completo** o el menú superior → **Exportar historial CSV**.
- Desde el detalle de un ejercicio o máquina, el botón de descarga exporta solo sus registros.
- CSV UTF-8 con fecha ISO, ejercicio, máquina, grupo, movimiento, kg, repeticiones e identificadores. Incluye todos los registros del ámbito elegido, independientemente de los filtros de búsqueda.
- Los datos con comas o comillas se escapan y se protegen los nombres que una hoja de cálculo podría interpretar como fórmulas.

El CSV sirve para consultar el historial en una hoja de cálculo. No incluye fotos y no tiene importación de historial.

## Exportar e importar rutinas

- Desde Rutinas puedes exportar todos tus planes; desde un plan puedes exportarlo individualmente.
- **Importar** abre un archivo JSON local, lo valida y muestra una vista previa antes de añadir las rutinas como copias nuevas. Nunca sobrescribe planes existentes ni carga registros de entrenamiento.
- Las rutinas importadas se pueden editar normalmente.
- El formato portable usa nombres y sugerencias de equipo, sin depender de identificadores de tu SQLite ni incluir pesos o fotos.
- Archivo de ejemplo: [examples/rutina_empujar.json](examples/rutina_empujar.json).
- Formato: `format: gym_log_routines`, `version: 1`, lista `routines`. Cada rutina incluye `name`, `day`, `groups`, `movement`, `exercises`. Los ejercicios usan `name`, `group`, `movement`, `machineHint`, `icon`, `sets`, `reps`.
- Se validan tipos, clasificaciones, límites y números positivos. Límite: 2 MB, 200 rutinas por archivo y 100 ejercicios por rutina. Un archivo inválido no se importa parcialmente.

En Linux aparece el diálogo para elegir dónde guardar. En Android/iOS se abre la hoja de compartir del sistema con el archivo para guardarlo o enviarlo según las aplicaciones disponibles. La aplicación no lo sube automáticamente a ningún servicio. La importación y la generación de archivos funcionan sin internet.

## Datos anteriores

La base sigue siendo `gym_log.sqlite` en el directorio de soporte privado de la app. Se migra automáticamente de versión 1 a 2 al iniciar la aplicación actualizada: cada máquina anterior conserva su equipo, foto, ejercicio asociado e historial; las rutinas anteriores se convierten en planes independientes conservando nombre, día, orden, series y repeticiones. El movimiento inicial de los datos migrados es **Mixto** y puedes editarlo.

Tablas: `machines`, `machine_visuals`, `exercises`, `workout_sets`, `routines`, `routine_exercises`. Se usan claves foráneas, transacciones e índices. Las fotos se guardan como BLOB en SQLite y no dependen de la caché de cámara. La ruta de la base se consulta en el menú → Almacenamiento local.

No hay copia completa automática ni sincronización. La exportación CSV y JSON no sustituye una copia de la base con fotos. Desinstalar o borrar los datos de la app puede eliminar el historial local.

## Ejecutar en este equipo

Flutter/Dart: `~/development/flutter`. Java: `~/development/java`. Android SDK: `~/Android/Sdk`. Extensiones Flutter y Dart configuradas para VSCodium.

```bash
cd ~/Projects/gym_log
source scripts/env.sh
flutter doctor -v
flutter devices
```

Linux:

```bash
./scripts/run.sh -d linux
```

Si faltan dependencias de escritorio en otro Debian/Ubuntu, ejecuta `./scripts/install-linux-deps.sh` con tu contraseña sudo. En Linux se eligen fotos desde archivos; la captura directa con cámara está habilitada en Android/iOS.

Android: conecta un teléfono con depuración USB, autorízalo y ejecuta `./scripts/run.sh -d ID_DEL_TELEFONO`.

```bash
source scripts/env.sh
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

El APK de pruebas está en `build/app/outputs/flutter-apk/app-debug.apk`. Usa `adb install -r` o instala como actualización para mantener los datos; no desinstales la versión anterior. Compilar iOS requiere macOS y Xcode. No incluye emulador Android ni destino web.

La primera instalación y compilación descargan herramientas. El registro, la agrupación y los planes funcionan offline una vez instalada la app.

## Validación

```bash
source scripts/env.sh
flutter analyze
flutter test
flutter build linux --debug
flutter build apk --debug
```

Las pruebas usan SQLite real en directorios temporales y cubren migración v1→v2, persistencia de fotos/iconos y series, agrupación y unión de equipos, edición de récords, borrados sin pérdida de historial ajeno, importación atómica de copias, validación del formato, exportación CSV y pantallas de ejercicios/rutinas.
