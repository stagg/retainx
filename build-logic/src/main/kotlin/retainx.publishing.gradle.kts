// Copyright (C) 2026 Josh Stagg
// SPDX-License-Identifier: MIT
import com.vanniktech.maven.publish.MavenPublishBaseExtension

plugins {
  id("com.vanniktech.maven.publish")
}

configure<MavenPublishBaseExtension> {
  publishToMavenCentral(automaticRelease = true)

  // MIT comes from POM_LICENCE_* in gradle.properties. Sources ported from Circuit stay Apache-2.0.
  pom {
    licenses {
      license {
        name.set("The Apache Software License, Version 2.0")
        url.set("https://www.apache.org/licenses/LICENSE-2.0.txt")
        distribution.set("repo")
      }
    }
  }
}
