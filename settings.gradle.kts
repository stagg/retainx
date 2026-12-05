// Copyright (C) 2026 Josh Stagg
// SPDX-License-Identifier: MIT

pluginManagement {
  includeBuild("build-logic")
  repositories {
    mavenCentral()
    google()
    gradlePluginPortal()
  }
}

dependencyResolutionManagement {
  repositories {
    mavenCentral()
    google()
  }
}

rootProject.name = "retainx-root"

include(":retainx")

include(":retainx-store")

include(":sample:shared")

include(":sample:android")

include(":sample:jvm")
