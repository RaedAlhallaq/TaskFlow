# Technical Notes — TaskFlow

## 1. Biggest Docker problem faced

**Problem:** The Laravel image build failed during `composer install` with:
```
> @php artisan package:discover --ansi
Could not open input file: artisan
Script @php artisan package:discover --ansi handling the post-autoload-dump event returned with error code 1
```

**Cause:** I copied only `composer.json` and `composer.lock` before running `composer install` (for better layer caching). Laravel's `composer.json` has a `post-autoload-dump` script that runs `php artisan package:discover`, which needs the `artisan` file — but `artisan` (and the rest of the app) had not been copied into the image yet.

**How we discovered it:** `docker compose up --build` stopped at the Laravel build step with the error above; the Go image built fine, so the failure was Laravel-specific.

**How we solved it:** Split dependency installation into two steps:
1. `composer install --no-dev ... --no-scripts` (dependencies only, no artisan needed).
2. Copy the full application source (`COPY laravel-app/ ./`).
3. `composer dump-autoload --optimize` (now `artisan` exists, so `package:discover` succeeds).

This keeps the dependency layer cacheable while fixing the missing-file error. The final image builds successfully and both containers report healthy (`taskflow-go` and `taskflow-web`).

## 2. Most important Git/GitHub lesson learned

Keeping the repository clean from the start (proper `.gitignore` for `vendor/`, `.env`, and build artifacts such as compiled Blade views) prevents large or secret files from ever entering history. Meaningful, scoped commits (feat/chore/docker/docs/fix/ci) make the project's progress readable and reviewable. A feature branch + Pull Request (Bonus G) keeps `main` stable while changes are reviewed.

## 3. VPS deployment experience (Assignment #3)

**Environment.** The iximiuz Labs Free Playground VM ran Ubuntu 26.04.1 LTS with 2 vCPUs, 3.9 GiB of visible RAM, and a 79G root filesystem. The dashboard showed an initial one-hour runtime. Git 2.53.0, Docker Engine 29.1.3, and Docker Compose 2.40.3 were verified on the VM.

**Docker did not start automatically.** Ubuntu installed the packages, but the installation log reported that the playground's service policy blocked automatic startup. Running `sudo systemctl enable --now docker` started the daemon. The Docker version check then returned the Engine version and the two services built successfully.

**Livewire behind the HTTPS proxy.** The public application initially returned HTTP 200, but its HTML contained `http://` links for Livewire's script and update endpoint. Laravel was generating URLs from the plain HTTP connection inside the VM. The app now generates HTTPS links when `APP_URL` is configured with that scheme.

The checkout was cloned from GitHub at `e8b1b67` and provisioned using the local deployment changes. Only Laravel's port 8000 was exposed through iximiuz. The Go API remained on the internal Compose network and the VM loopback interface. From outside the VM, `/`, `/up`, `/tasks`, and `/books` returned HTTP 200. The books page displayed the Go seed data, and the browser's completed-task filter returned the single matching task through Livewire. The public demo URL expires with the session.
