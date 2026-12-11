package com.coppel.firebase;

import com.google.firebase.FirebaseApp;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.Notification;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.util.Base64;
import java.util.Map;

public class FirebaseNotificationService {

    private static final Logger logger = LoggerFactory.getLogger(FirebaseNotificationService.class);
    private static boolean isInitialized = false;

    private static synchronized void ensureInitialized(String base64Credentials) {
        if (!isInitialized) {
            try {
                if (FirebaseApp.getApps().isEmpty()) {
                    logger.info("Inicializando FirebaseApp de forma Lazy...");
                    
                    if (base64Credentials != null && !base64Credentials.trim().isEmpty()) {
                        byte[] decodedBytes = Base64.getDecoder().decode(base64Credentials);
                        String jsonCredentials = new String(decodedBytes);
                        FirebaseInitializer.initialize(jsonCredentials);
                        isInitialized = true;
                    } else {
                        logger.error("No se proporcionaron las credenciales de Firebase en Base64");
                    }
                } else {
                    isInitialized = true;
                }
            } catch (Exception e) {
                logger.error("Error al inicializar Firebase de forma Lazy: ", e);
            }
        }
    }

    /**
     * Envía una notificación Push a un dispositivo específico usando su token FCM.
     *
     * @param token El token de registro FCM del dispositivo destino.
     * @param title El título de la notificación.
     * @param body El cuerpo/mensaje de la notificación.
     * @param data Datos adicionales (payload) a enviar con la notificación (ej. absence_id, tipo).
     * @param base64Credentials Las credenciales de Firebase en formato Base64.
     * @return true si se envió correctamente, false en caso contrario.
     */
    public static boolean sendPushNotification(String token, String title, String body, Map<String, String> data, String base64Credentials) {
        ensureInitialized(base64Credentials);
        
        if (token == null || token.trim().isEmpty()) {
            logger.warn("No se puede enviar notificación: el token FCM es nulo o vacío.");
            return false;
        }

        try {
            Notification notification = Notification.builder()
                    .setTitle(title)
                    .setBody(body)
                    .build();

            Message.Builder messageBuilder = Message.builder()
                    .setToken(token)
                    .setNotification(notification);

            // Asegurar que el mapa data exista para poder agregar id_sistema
            Map<String, String> payloadData = data;
            if (payloadData == null) {
                payloadData = new java.util.HashMap<>();
            }
            
            // Inyectar id_sistema = 10 para que la app abra el módulo de vacaciones
            payloadData.put("id_sistema", "10");

            messageBuilder.putAllData(payloadData);

            Message message = messageBuilder.build();

            String response = FirebaseMessaging.getInstance().send(message);
            logger.info("Notificación enviada exitosamente. Message ID: {}", response);
            return true;

        } catch (FirebaseMessagingException e) {
            logger.error("Error al enviar notificación Push a token {}: {}", token, e.getMessage(), e);
            return false;
        } catch (Exception e) {
            logger.error("Error inesperado al enviar notificación Push: ", e);
            return false;
        }
    }
}
