# Environment asset credits

The Android build downloads the following original 3D models from the Shooter Asset Library. Its `LICENSE` identifies the Kenney and Quaternius model files as CC0 1.0 public-domain assets, including commercial use and redistribution.

Source: https://github.com/Touhid-HZ/shooter-asset-library
License statement: https://github.com/Touhid-HZ/shooter-asset-library/blob/main/LICENSE

Bundled models:
- Kenney City Industrial Building A, B and C
- Kenney Space Machine Generator and Generator Large
- Kenney Space Rover
- Quaternius Spaceship
- Quaternius Sci-Fi Eye Drone

These models are downloaded during the Android workflow and packed into the APK. They are available offline after installation. The workflow pins the source repository to its `main` branch; a later release should pin a specific commit SHA for fully reproducible asset builds.
