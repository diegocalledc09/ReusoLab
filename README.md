# ReusoLab

App iOS para que estudiantes ofrezcan, busquen y regalen materiales que otros pueden reutilizar. Es un piloto académico.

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

## Cómo abrirlo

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
