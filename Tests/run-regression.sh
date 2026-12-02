#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
test_build_dir="$(mktemp -d /tmp/reusolab-tests.XXXXXX)"
trap 'rm -rf "$test_build_dir"' EXIT
xcrun swiftc -module-cache-path "$test_build_dir/cache" \
  "$project_root"/ReusoLab/Model/*.swift \
  "$project_root/ReusoLab/Service/LocalDataService.swift" \
  "$project_root/ReusoLab/Service/PublicationService.swift" \
  "$project_root/ReusoLab/Service/ChatService.swift" \
  "$project_root/ReusoLab/Service/AuthService.swift" \
  "$project_root/ReusoLab/Configuration/SupabaseConfiguration.swift" \
  "$project_root/ReusoLab/ViewModel/ReusoLabViewModel.swift" \
  "$project_root/ReusoLab/ViewModel/ExploreViewModel.swift" \
  "$project_root/Tests/MVVMRegression.swift" \
  -o "$test_build_dir/regression"
"$test_build_dir/regression"
