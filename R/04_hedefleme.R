# MIS 420 - Motor Insurance Policy Lapse (Retention)
# 04: Hedefleme. En riskli %10 ve %20'nin yakaladigi churn, lift, gains grafigi
# ve ACIKCA VARSAYIM olarak isaretlenmis maliyet senaryolari.
# Girdi: scores.csv (test, 03'ten) + clean.csv (Premium icin). Konsol metni Ingilizce.

sc <- read.csv("data/processed/scores.csv", stringsAsFactors = FALSE)
cl <- read.csv("data/processed/clean.csv",  stringsAsFactors = FALSE)

# Elde tutma degerini (veriden) hesaplamak icin Premium'u test satirlarina ekle.
cl_k <- cl[, c("ID", "Date_next_renewal", "Premium")]
sc <- merge(sc, cl_k, by = c("ID", "Date_next_renewal"), all.x = TRUE)
cat("Rows after merge:", nrow(sc), "(should match scores.csv: 33180)\n")

# Secilen model: lojistik regresyon (03'te daha yuksek AUC).
sc$score <- sc$p_logit

N        <- nrow(sc)                 # test musterisi sayisi
churn_N  <- sum(sc$churn)            # gercek churn sayisi
base     <- mean(sc$churn)           # genel churn orani
cat("Test customers:", N, "| churners:", churn_N,
    "| base churn rate:", round(100 * base, 1), "%\n")

# ============================================================
# 1) SKORA GORE SIRALA, KUMULATIF GAINS / LIFT
# ============================================================
ord <- order(sc$score, decreasing = TRUE)   # en riskli en ustte
g   <- sc$churn[ord]
cum_churn <- cumsum(g)                       # kumulatif yakalanan churn

# Hedefleme esikleri icin yardimci: ilk k musteriyi hedefle.
hedef_ozet <- function(oran) {
  k         <- round(N * oran)
  yakalanan <- cum_churn[k]
  capture   <- yakalanan / churn_N           # yakalanan churn pay
  lift      <- (yakalanan / k) / base        # bu grubun churn'u / genel churn
  data.frame(Target_pct   = paste0(round(100 * oran), "%"),
             Customers     = k,
             Churners_caught = yakalanan,
             Capture_pct   = round(100 * capture, 1),
             Lift          = round(lift, 2))
}

cat("\n--- Targeting summary (logistic model, 2018 test) ---\n")
ozet <- rbind(hedef_ozet(0.10), hedef_ozet(0.20))
print(ozet, row.names = FALSE)
write.csv(ozet, "outputs/tables/targeting_summary.csv", row.names = FALSE)

# Decile bazli lift tablosu (sunum/gorsel icin)
decile      <- ceiling((1:N) / N * 10)
dec_churn   <- tapply(g, decile, mean)        # her decile'in churn orani
dec_lift    <- dec_churn / base
cat("\n--- Lift by decile (1 = riskiest 10%) ---\n")
print(round(dec_lift, 2))

# ============================================================
# 2) GAINS VE LIFT GRAFIKLERI (Ingilizce)
# ============================================================
pct_musteri <- (1:N) / N                      # kumulatif hedeflenen musteri pay
pct_churn   <- cum_churn / churn_N            # kumulatif yakalanan churn pay

png("outputs/figures/gains_lift.png", width = 1000, height = 480, res = 110)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))

# (a) Cumulative gains chart
plot(c(0, pct_musteri), c(0, pct_churn), type = "l", lwd = 2, col = "#4C72B0",
     xlab = "Share of customers targeted", ylab = "Share of churners captured",
     main = "Cumulative gains (2018 test)")
abline(0, 1, lty = 2, col = "grey60")         # rastgele hedefleme
# %10 ve %20 noktalarini isaretle
for (o in c(0.10, 0.20)) {
  k <- round(N * o)
  points(o, pct_churn[k], pch = 19, col = "#C44E52")
  text(o, pct_churn[k], paste0(round(100 * pct_churn[k]), "%"),
       pos = 4, cex = 0.8, col = "#C44E52")
}
legend("bottomright", bty = "n", lwd = c(2, 1), lty = c(1, 2),
       col = c("#4C72B0", "grey60"), legend = c("Model", "Random"))

# (b) Lift by decile
bp <- barplot(dec_lift, col = "#4C72B0", border = NA, ylim = c(0, max(dec_lift) * 1.15),
              xlab = "Risk decile (1 = riskiest)", ylab = "Lift",
              main = "Lift by decile", names.arg = 1:10)
abline(h = 1, lty = 2, col = "grey40")        # lift = 1 (rastgele)
text(bp, dec_lift + 0.08, round(dec_lift, 2), cex = 0.75)
dev.off()
cat("\ngains_lift.png written.\n")

# ============================================================
# 3) MALIYET SENARYOLARI  -- ACIKCA VARSAYIM --
# ============================================================
# ASSUMPTION 1: Campaign cost per contacted policy (outreach + offer handling).
cost_per_contact <- 20       # EUR  (ASSUMPTION, not from data)
# ASSUMPTION 2: Save rate = share of targeted churners actually retained.
save_rates <- c(0.20, 0.30, 0.40)             # (ASSUMPTION, not from data)
# DATA-BASED anchor: value of a retained churner = their average annual premium.
retained_value <- mean(sc$Premium[sc$churn == 1], na.rm = TRUE)
cat("\n[Assumptions] cost/contact = EUR", cost_per_contact,
    "| save rates =", paste0(100 * save_rates, "%", collapse = "/"),
    "\n[From data]   retained value = avg annual premium of churners = EUR",
    round(retained_value, 1), "\n")

senaryo <- function(oran, s) {
  k         <- round(N * oran)
  yakalanan <- cum_churn[k]
  saved     <- yakalanan * s                  # kurtarilan churner
  benefit   <- saved * retained_value
  cost      <- k * cost_per_contact
  net       <- benefit - cost
  data.frame(Target     = paste0(round(100 * oran), "%"),
             Save_rate  = paste0(round(100 * s), "%"),
             Contacted  = k,
             Saved      = round(saved),
             Benefit_EUR = round(benefit),
             Cost_EUR   = cost,
             Net_EUR    = round(net),
             ROI        = round(net / cost, 2))
}

tablolar <- list()
for (o in c(0.10, 0.20)) for (s in save_rates) tablolar[[paste(o, s)]] <- senaryo(o, s)
mal <- do.call(rbind, tablolar)
cat("\n--- Cost scenarios (ASSUMPTIONS stated above) ---\n")
print(mal, row.names = FALSE)
write.csv(mal, "outputs/tables/cost_scenarios.csv", row.names = FALSE)

# ============================================================
# 4) BREAK-EVEN SAVE RATE  (net = 0 icin gereken save rate)
# ============================================================
# net = captured * s * retained_value - k * cost_per_contact = 0
#  =>  s* = (k * cost_per_contact) / (captured * retained_value)
breakeven <- function(oran) {
  k         <- round(N * oran)
  yakalanan <- cum_churn[k]
  s_star    <- (k * cost_per_contact) / (yakalanan * retained_value)
  data.frame(Target = paste0(round(100 * oran), "%"),
             Breakeven_save_rate = paste0(round(100 * s_star, 1), "%"))
}
cat("\n--- Break-even save rate (cost EUR", cost_per_contact,
    "/ retained value EUR", round(retained_value, 1), ") ---\n")
print(rbind(breakeven(0.10), breakeven(0.20)), row.names = FALSE)
