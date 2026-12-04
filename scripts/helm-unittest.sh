#!/usr/bin/env sh
set -e

# the coverage and parallel flags used below exist since helm-unittest 1.3.0, and the duplicate key
# test of the hivemq-platform chart relies on the values file parser fix of that release
MIN_UNITTEST_VERSION="1.3.0"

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
  echo "Helm plugin 'unittest' is not installed"
  exit 1
fi
if ! version_at_least "$MIN_UNITTEST_VERSION" "$UNITTEST_VERSION"; then
  echo "Helm plugin 'unittest' $UNITTEST_VERSION is too old, $MIN_UNITTEST_VERSION or newer is required (run 'helm plugin update unittest')"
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
      helm unittest "./charts/$CHART" -f './tests/**/*_test.yaml' --parallel --coverage-format cobertura --coverage-file "$COVERAGE_DIR/$CHART.xml"
    else
      helm unittest "./charts/$CHART" -f './tests/**/*_test.yaml' --parallel
    fi
  fi
done

if [ "$MATCHED" = false ]; then
  echo "Unknown chart '$CHART_FILTER', expected one of: $CHARTS"
  exit 1
fi
