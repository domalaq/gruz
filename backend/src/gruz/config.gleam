//// Application configuration loaded from environment variables.

import envoy
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/result
import wisp

pub type S3Config {
  S3Config(
    endpoint: String,
    archive_endpoint: String,
    region: String,
    bucket_active: String,
    bucket_archive: String,
    access_key: String,
    secret_key: String,
  )
}

pub type OtpProvider {
  DevConsole
  MobizonKz(api_key: String)
  SmscKz(login: String, password: String)
}

pub type AppConfig {
  AppConfig(
    app_env: String,
    port: Int,
    secret_key_base: String,
    cors_origin: String,
    database_url: Option(String),
    s3: S3Config,
    otp_provider: OtpProvider,
  )
}

pub fn load() -> AppConfig {
  let app_env = envoy.get("APP_ENV") |> result.unwrap("development")

  let port =
    envoy.get("PORT")
    |> result.try(int.parse)
    |> result.unwrap(4000)

  let secret_key_base =
    envoy.get("SECRET_KEY_BASE")
    |> result.unwrap(wisp.random_string(64))

  let cors_origin =
    envoy.get("CORS_ORIGIN")
    |> result.unwrap("http://localhost:5173")

  let database_url = case envoy.get("DATABASE_URL") {
    Ok("") -> None
    Ok(url) -> Some(url)
    Error(_) -> None
  }

  let s3 =
    S3Config(
      endpoint: envoy.get("S3_ENDPOINT")
        |> result.unwrap("https://object.pscloud.io"),
      archive_endpoint: envoy.get("S3_ARCHIVE_ENDPOINT")
        |> result.unwrap("https://archive.pscloud.io"),
      region: envoy.get("S3_REGION") |> result.unwrap("kz-ala-1"),
      bucket_active: envoy.get("S3_BUCKET_ACTIVE")
        |> result.unwrap("gruz-active-docs"),
      bucket_archive: envoy.get("S3_BUCKET_ARCHIVE")
        |> result.unwrap("gruz-legal-archive-5y"),
      access_key: envoy.get("S3_ACCESS_KEY") |> result.unwrap("dev-key"),
      secret_key: envoy.get("S3_SECRET_KEY") |> result.unwrap("dev-secret"),
    )

  let otp_provider = case envoy.get("SMS_PROVIDER") {
    Ok("mobizon") ->
      MobizonKz(api_key: envoy.get("MOBIZON_API_KEY") |> result.unwrap(""))
    Ok("smsc") ->
      SmscKz(
        login: envoy.get("SMSC_LOGIN") |> result.unwrap(""),
        password: envoy.get("SMSC_PASSWORD") |> result.unwrap(""),
      )
    _ -> DevConsole
  }

  AppConfig(
    app_env:,
    port:,
    secret_key_base:,
    cors_origin:,
    database_url:,
    s3:,
    otp_provider:,
  )
}
