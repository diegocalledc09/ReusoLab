# Autollenado de publicaciones — 24/11/2026

El usuario guardó GEMINI_API_KEY en Secrets y desplegó analyze-material desde el dashboard; la captura confirma una versión desplegada. No se hizo una llamada real ni una compilación en esta integración, por petición del usuario de probar personalmente.

## Contrato
POST /functions/v1/analyze-material con Authorization: Bearer <access token de sesión>, apikey pública y JSON {"imageBase64":"JPEG en base64"}. Respuesta: identifiable (Bool), title, category, description, notes (String). Categorías actuales: Maquetas, Electrónica, Arte, Herramientas. Secret GEMINI_MODEL opcional; función proporcionada usa gemini-3.5-flash-lite por defecto. La clave privada permanece en Supabase.

## iOS
Service/MaterialAIService.swift envía la imagen comprimida con límite de 1 MB. ViewModel/CreateMaterialViewModel.swift aplica sugerencias solo a campos vacíos o sugeridos previamente y sin cambios durante la petición. Cancela/descarta respuestas antiguas; evita repetir un análisis completado. View/Tengo/CreateView.swift permite desactivar autollenado antes de elegir foto y reintentar fallos; muestra actividad y errores; ya no carga el ejemplo fijo de cables. No publica automáticamente. Medidas, zona y funcionamiento los declara el usuario.

## Pendientes
- Verificar manualmente una foto real y permisos del gateway de Edge Functions. Un 401 puede provenir del gateway o de la función; no desactivar controles sin revisar el error y la validación interna.
- Añadir cuota persistente por usuario antes de abrir el piloto a más personas. El cliente impide duplicados en el formulario, no es un límite de consumo del servidor.
- Separar categorías de materiales, usos múltiples y estado físico en app/SQL/función conjuntamente. Esta versión respeta el contrato ya desplegado.
- Guardar en el repositorio una exportación del código realmente desplegado antes de siguientes cambios de servidor.
- Recordatorios de entrega y limpieza de fotos todavía no implementados.

El nivel gratuito del proveedor tiene cuotas y condiciones propias. No se probó facturación ni disponibilidad del modelo para la cuenta del usuario.
