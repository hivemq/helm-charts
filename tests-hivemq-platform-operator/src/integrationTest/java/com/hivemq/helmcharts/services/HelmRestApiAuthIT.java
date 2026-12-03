package com.hivemq.helmcharts.services;

import com.hivemq.helmcharts.AbstractHelmChartIT;
import com.hivemq.helmcharts.util.CertificatesUtil;
import com.hivemq.helmcharts.util.K8sUtil;
import com.hivemq.helmcharts.util.RestAPIUtil;
import org.jetbrains.annotations.NotNull;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.io.TempDir;

import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Base64;
import java.util.Map;
import java.util.concurrent.TimeUnit;

import static com.hivemq.helmcharts.util.CertificatesUtil.DEFAULT_KEYSTORE_PASSWORD;

class HelmRestApiAuthIT extends AbstractHelmChartIT {

    private static final int REST_API_SERVICE_PORT_8890 = 8890;

    private final @NotNull String restApiServiceName8890 =
            "hivemq-%s-rest-%s".formatted(platformReleaseName, REST_API_SERVICE_PORT_8890);

    @TempDir
    private @NotNull Path tmp;

    @Test
    @Timeout(value = 5, unit = TimeUnit.MINUTES)
    void platformChart_whenAuthEnabled_thenCallsEndpoint() throws Exception {
        CertificatesUtil.generateCertificates(tmp.toFile());
        final var encoder = Base64.getEncoder();
        final var keystore = tmp.resolve("keystore.jks");
        final var keystoreContent = Files.readAllBytes(keystore);
        final var base64KeystoreContent = encoder.encodeToString(keystoreContent);
        K8sUtil.createSecret(client,
                platformNamespace,
                "rest-api-keystore",
                Map.of("keystore.jks", base64KeystoreContent));
        K8sUtil.createSecret(client,
                platformNamespace,
                "rest-api-keystore-password",
                "keystore.password",
                encoder.encodeToString(DEFAULT_KEYSTORE_PASSWORD.getBytes(StandardCharsets.UTF_8)));

        K8sUtil.createConfigMap(client, platformNamespace, "ese-config-map.yml");
        K8sUtil.createConfigMap(client, platformNamespace, "ese-file-realm-config-map.yml");

        installPlatformChartAndWaitToBeRunning("/files/rest-api-with-auth-values.yaml");

        RestAPIUtil.assertAuth(client, platformNamespace, restApiServiceName8890, REST_API_SERVICE_PORT_8890, true);
        RestAPIUtil.assertAuth(client,
                platformNamespace,
                restApiServiceName8890,
                REST_API_SERVICE_PORT_8890,
                true,
                "user",
                "wrong-password",
                HttpURLConnection.HTTP_UNAUTHORIZED);
        RestAPIUtil.assertAuth(client,
                platformNamespace,
                restApiServiceName8890,
                REST_API_SERVICE_PORT_8890,
                true,
                "/api/v1/management/backups",
                HttpURLConnection.HTTP_FORBIDDEN);
    }
}
