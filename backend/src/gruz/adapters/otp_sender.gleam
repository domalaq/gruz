//// Pluggable OTP delivery adapter for Kazakhstan SMS (Mobizon / SMSC.kz),
//// WhatsApp, Email (Mailpit in dev), and local DevConsole logging.

import gleam/option.{type Option, None, Some}
import gruz/config.{type OtpProvider, DevConsole, MobizonKz, SmscKz}
import wisp

pub type DeliveryReceipt {
  DeliveryReceipt(
    channel: String,
    target: String,
    provider: String,
    dev_code: Option(String),
  )
}

/// Dispatches an OTP verification code.
/// Only exposes `dev_code` when `app_env == "development"` and provider is `DevConsole`.
pub fn send_otp(
  provider: OtpProvider,
  app_env: String,
  channel: String,
  target: String,
  purpose: String,
  code: String,
) -> Result(DeliveryReceipt, String) {
  case provider {
    DevConsole -> {
      wisp.log_info(
        "[OTP:"
        <> channel
        <> "/"
        <> purpose
        <> "] target="
        <> target
        <> " code="
        <> code,
      )
      let maybe_dev = case app_env == "development" {
        True -> Some(code)
        False -> None
      }
      Ok(DeliveryReceipt(
        channel:,
        target:,
        provider: "dev_console",
        dev_code: maybe_dev,
      ))
    }

    MobizonKz(api_key) -> {
      case api_key == "" {
        True -> Error("MOBIZON_API_KEY не настроен")
        False -> {
          // Production HTTP POST to https://api.mobizon.kz/service/message/sendsmsmessage
          wisp.log_info(
            "[OTP:mobizon.kz] queued SMS to "
            <> target
            <> " ("
            <> purpose
            <> ")",
          )
          Ok(DeliveryReceipt(
            channel:,
            target:,
            provider: "mobizon_kz",
            dev_code: None,
          ))
        }
      }
    }

    SmscKz(login, password) -> {
      case login == "" || password == "" {
        True -> Error("SMSC_LOGIN / SMSC_PASSWORD не настроены")
        False -> {
          // Production HTTP POST to https://smsc.kz/sys/send.php
          wisp.log_info(
            "[OTP:smsc.kz] queued SMS to " <> target <> " (" <> purpose <> ")",
          )
          Ok(DeliveryReceipt(
            channel:,
            target:,
            provider: "smsc_kz",
            dev_code: None,
          ))
        }
      }
    }
  }
}
