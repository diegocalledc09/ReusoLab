# ReusoLab

> Lo que sobra hoy, sirve mañana.

App iOS para que estudiantes ofrezcan, busquen y regalen materiales que otros pueden reutilizar. Es un piloto académico.

- **Problema:** al terminar un curso o proyecto sobran materiales útiles, mientras otro estudiante necesita comprarlos.
- **Para quién:** estudiantes que hacen maquetas, electrónica, arte o talleres.
- **Video en YouTube:** pendiente.
- **Ficha en Vitrina:** pendiente.

## Capturas

| Buscar | Detalle | Publicar | Ayuda con IA |
|---|---|---|---|
| ![Lista de materiales](Docs/capturas/01-busco.png) | ![Detalle de un material](Docs/capturas/02-detalle.png) | ![Mis publicaciones](Docs/capturas/03-tengo.png) | ![Datos sugeridos por la IA](Docs/capturas/04-ia.png) |

## Qué hace

- **Cuenta:** ingreso con código por correo o con Google.
- **Publicaciones:** crear, editar y borrar materiales con foto. Borrar oculta la publicación y conserva los chats.
- **Ayuda con IA (opcional):** sugiere título, categoría y descripción a partir de la foto.
- **Búsqueda:** por texto, categoría y distrito. También se pueden guardar materiales.
- **Chat:** conversación entre quien ofrece y quien pide, con sugerencias de lugar de encuentro por distrito.
- **Entrega:** estados Disponible, Reservado y Entregado.

## Tecnología

- Swift y SwiftUI, arquitectura MVVM, iOS 17 o posterior.
- Supabase: cuentas, base de datos, fotos y función de IA. Los permisos se controlan en la base de datos (RLS).
- GoogleSignIn-iOS mediante Swift Package Manager.

## Arquitectura

`View` (pantalla) → `ViewModel` (estado y reglas) → `Service` (red y archivos) → Supabase.

- Los servicios usan peticiones REST con `async/await`.
- El token para renovar la sesión se guarda en el Keychain del iPhone.
- La app solo contiene la dirección y la clave pública de Supabase. La clave de Gemini está en los secretos del servidor.

## Inteligencia artificial

1. La persona elige una foto con la opción **Rellenar al elegir una foto** activa.
2. `MaterialAIService` la envía a la función `analyze-material` de Supabase.
3. La función comprueba la sesión y consulta a Gemini.
4. La app muestra título, categoría y descripción para que la persona los corrija. No publica sola.

Mientras espera muestra «Analizando el material…». Si falla, muestra el error, permite reintentar y se puede llenar todo a mano.

**Cómo probarla:** entra con tu cuenta → Tengo → Ofrecer un material → Elegir fotografía. Comprueba que se llenen los datos.

**Resultado:** el 3 de diciembre de 2026, en el simulador, una foto de varillas dio «Varillas de madera», categoría Maquetas. Falta repetirlo en un iPhone físico.

## Cómo abrirlo

Compilado con Xcode 27.0. Requiere iOS 17 o posterior e internet. La configuración pública ya está incluida.

1. Abre `ReusoLab.xcodeproj` en Xcode y espera a que descargue los paquetes.
2. Elige el esquema `ReusoLab` y un simulador.
3. Ejecuta con Cmd + R.

## Pruebas

```bash
bash Tests/run-regression.sh
python3 -I Tests/verify-theme.py
```

## Carpetas

| Carpeta | Contenido |
|---|---|
| `ReusoLab/Model` | Datos |
| `ReusoLab/Service` | Conexión con Supabase, fotos e IA |
| `ReusoLab/ViewModel` | Lógica |
| `ReusoLab/View` | Pantallas |
| `Backend` | Cambios de la base de datos, en orden |
| `Tests` | Pruebas |

## Límites conocidos

- Los avisos de mensajes solo funcionan con la app abierta.
- Los correos de Gmail se aceptan solo para la demostración; no prueban que alguien sea estudiante.
- El simulador no recorta el objeto de la foto; esa función necesita un iPhone.
