#!/usr/bin/env sh
set -e

# the plugin version CI installs, and the minimum for local runs: the coverage flags used below and the values
# file parser fix the duplicate key test of the hivemq-platform chart relies on exist since helm-unittest 1.3.0
MIN_UNITTEST_VERSION=$(cat "$(dirname "$0")/../.helm-unittest-version")

# check if binaries are installed
IS_HELM_INSTALLED=$(which helm >/dev/null 2>&1 || echo "Helm is not installed")
if [ -n "$IS_HELM_INSTALLED" ]; then
  echo "$IS_HELM_INSTALLED"
  exit 1
fi

# returns 0 when the second version is at least the first one, comparing major.minor.patch numerically
version_at_least() {
  printf '%s\n%s\n' "$1" "$2" | awk -F. '
    NR == 1 { for (i = 1; i <= 3; i++) min[i] = $i + 0; next }
    { for (i = 1; i <= 3; i++) { if ($i + 0 > min[i]) exit 0; if ($i + 0 < min[i]) exit 1 } exit 0 }'
}

# check if the 'unittest' Helm plugin is installed and recent enough
UNITTEST_VERSION=$(helm plugin list | awk '$1 == "unittest" {print $2}')
if [ -z "$UNITTEST_VERSION" ]; then
  echo "Helm plugin 'unittest' is not installed, run:"
  echo "  helm plugin install https://github.com/helm-unittest/helm-unittest.git --version $MIN_UNITTEST_VERSION --verify=false"
  exit 1
fi
if ! version_at_least "$MIN_UNITTEST_VERSION" "$UNITTEST_VERSION"; then
  echo "Helm plugin 'unittest' $UNITTEST_VERSION is too old, $MIN_UNITTEST_VERSION or newer is required, run:"
  echo "  helm plugin uninstall unittest"
  echo "  helm plugin install https://github.com/helm-unittest/helm-unittest.git --version $MIN_UNITTEST_VERSION --verify=false"
  exit 1
fi

CHARTS="hivemq-edge hivemq-platform hivemq-platform-operator hivemq-swarm"
CHART_FILTER="$1"
MATCHED=false

# when COVERAGE_DIR is set, a Cobertura coverage report is written there for each chart
for CHART in ${CHARTS}; do
  if [ -z "$CHART_FILTER" ] || [ "$CHART" = "$CHART_FILTER" ]; then
    MATCHED=true
    if [ -n "$COVERAGE_DIR" ]; then
      mkdir -p "$COVERAGE_DIR"
    fi
    # shellcheck disable=SC2086
    helm unittest "./charts/$CHART" -f './tests/**/*_test.yaml' --parallel ${COVERAGE_DIR:+--coverage-file "$COVERAGE_DIR/$CHART.xml"}
  fi
done

if [ "$MATCHED" = false ]; then
  echo "Unknown chart '$CHART_FILTER', expected one of: $CHARTS"
  exit 1
fi
