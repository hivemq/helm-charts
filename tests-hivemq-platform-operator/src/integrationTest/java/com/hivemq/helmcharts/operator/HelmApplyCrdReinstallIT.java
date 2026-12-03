package com.hivemq.helmcharts.operator;

import io.fabric8.kubernetes.api.model.ManagedFieldsEntry;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;
import static org.awaitility.Durations.ONE_MINUTE;

class HelmApplyCrdReinstallIT extends AbstractHelmApplyCrdIT {

    @Test
    @Timeout(value = 5, unit = TimeUnit.MINUTES)
    void withCrdAppliedByOperator_operatorIsRunning() throws Exception {
        installAndAssertRunningOperator(".*HiveMQ Platform CRD is not deployed");
        helmChartContainer.uninstallRelease(operatorReleaseName, operatorNamespace);

        final var crdUpToDate = waitForOperatorLog(".*HiveMQ Platform CRD is up to date \\(version: .*\\)");
        installPlatformOperatorChartAndWaitToBeRunning();
        await().atMost(ONE_MINUTE).until(crdUpToDate::isDone);

        final var crd = client.apiextensions().v1().customResourceDefinitions().withName(CRD_NAME).get();
        assertThat(crd.getMetadata().getManagedFields()) //
                .extracting(ManagedFieldsEntry::getManager)
                .contains("helm");
    }
}
