package com.coppel.firebase;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;

public class FirebaseInitializer {

    private static final Logger logger = LoggerFactory.getLogger(FirebaseInitializer.class);
    private static boolean isInitialized = false;

    /**
     * Inicializa FirebaseApp usando el JSON de la Service Account pasado como String.
     * Este método debe ser llamado al inicio de la aplicación Mule (ej. en un flujo de inicio).
     *
     * @param serviceAccountJson El contenido del archivo JSON de la Service Account.
     */
    public static synchronized void initialize(String serviceAccountJson) {
        if (isInitialized) {
            logger.info("FirebaseApp ya está inicializado.");
            return;
        }

        try {
            logger.info("Iniciando inicialización de Firebase SDK...");
            InputStream serviceAccountStream = new ByteArrayInputStream(serviceAccountJson.getBytes(StandardCharsets.UTF_8));

            FirebaseOptions options = FirebaseOptions.builder()
                    .setCredentials(GoogleCredentials.fromStream(serviceAccountStream))
                    .build();

            FirebaseApp.initializeApp(options);
            isInitialized = true;
            logger.info("Firebase SDK inicializado correctamente.");
        } catch (Exception e) {
            logger.error("Error al inicializar Firebase SDK: ", e);
            throw new RuntimeException("Error al inicializar Firebase SDK", e);
        }
    }
}
