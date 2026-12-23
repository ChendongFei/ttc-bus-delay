#### Preamble ####
# Purpose: Model whether a logged incident delays service, with logistic
#          regression and gradient boosting
# Author: Chendong Fei
# Date: 23 November 2024 (split and missing routes fixed 22 December 2026)
# Contact: chendongfei0912@gmail.com
# License: MIT

#### Workspace setup ####
library(tidyverse)
library(arrow)
library(caret)
library(pROC)
library(gbm)
library(broom)

data <- read_parquet("data/processed/analysis_data.parquet")

#### Preprocessing ####
data$Day <- as.factor(data$Day)
data$Incident <- as.factor(data$Incident)
data$Direction <- as.factor(data$Direction)

# hour of day
data$Time <- as.numeric(substr(as.character(data$Time), 1, 2))

# 500 incidents have no route. glm() would silently drop them.
data$Route[is.na(data$Route)] <- "Missing"

# most frequent direction for the missing ones
data$Direction[is.na(data$Direction)] <-
  names(sort(table(data$Direction), decreasing = TRUE))[1]

#### Train/test split ####
set.seed(42)
train_index <- createDataPartition(factor(data$delay), p = 0.8, list = FALSE)
train_data <- data[train_index, ]
test_data <- data[-train_index, ]

for (col in c("Route", "Day", "Incident", "Direction")) {
  train_data[[col]] <- as.factor(train_data[[col]])
  test_data[[col]] <- factor(test_data[[col]], levels = levels(train_data[[col]]))
}

# A few rare routes only show up in the test rows and glm() cannot score them,
# so leave those rows out for both models.
test_data <- test_data[!is.na(test_data$Route), ]

#### Logistic regression ####
logit_model <- glm(delay ~ Route + Time + Day + Incident + Direction,
                   data = train_data, family = binomial(link = "logit"))

test_data$logit_prob <- predict(logit_model, newdata = test_data, type = "response")
test_data$logit_class <- ifelse(test_data$logit_prob >= 0.5, 1, 0)

confusion_matrix <- table(Predicted = test_data$logit_class, Actual = test_data$delay)
accuracy  <- sum(diag(confusion_matrix)) / sum(confusion_matrix)
precision <- confusion_matrix[2, 2] / sum(confusion_matrix[2, ])
recall    <- confusion_matrix[2, 2] / sum(confusion_matrix[, 2])
f1_score  <- 2 * (precision * recall) / (precision + recall)
logit_roc <- roc(test_data$delay, test_data$logit_prob, quiet = TRUE)
logit_auc <- as.numeric(auc(logit_roc))

#### Gradient boosting ####
gbm_model <- gbm(
  formula = delay ~ Route + Time + Day + Incident + Direction,
  data = train_data,
  distribution = "bernoulli",
  n.trees = 100,
  interaction.depth = 3,
  shrinkage = 0.01,
  verbose = FALSE
)

gbm_prob <- predict(gbm_model, newdata = test_data, n.trees = 100, type = "response")
gbm_roc <- roc(test_data$delay, gbm_prob, quiet = TRUE)
gbm_auc <- as.numeric(auc(gbm_roc))

gbm_class <- ifelse(gbm_prob >= 0.5, 1, 0)
gbm_confusion <- table(Predicted = gbm_class, Actual = test_data$delay)
gbm_accuracy  <- sum(diag(gbm_confusion)) / sum(gbm_confusion)
gbm_precision <- gbm_confusion[2, 2] / sum(gbm_confusion[2, ])
gbm_recall    <- gbm_confusion[2, 2] / sum(gbm_confusion[, 2])
gbm_f1        <- 2 * (gbm_precision * gbm_recall) / (gbm_precision + gbm_recall)

#### Save results ####
dir.create("results", showWarnings = FALSE)
dir.create("models", showWarnings = FALSE)
metrics <- tibble(
  model = c(rep("Logistic regression", 5), rep("Gradient boosting", 5)),
  metric = rep(c("Accuracy", "Precision", "Recall", "F1-Score", "ROC-AUC"), 2),
  value = round(c(accuracy, precision, recall, f1_score, logit_auc,
                  gbm_accuracy, gbm_precision, gbm_recall, gbm_f1, gbm_auc), 4)
)
write_csv(metrics, "results/model_metrics.csv")

# which variables the boosted trees actually use
importance <- as_tibble(summary(gbm_model, plotit = FALSE)) %>%
  rename(variable = var, relative_influence = rel.inf) %>%
  mutate(relative_influence = round(relative_influence, 1))
write_csv(importance, "results/gbm_importance.csv")

png("results/roc_comparison.png", width = 1200, height = 900, res = 160)
plot(logit_roc, col = "blue", lwd = 2, legacy.axes = TRUE,
     xlab = "1 - Specificity", ylab = "Sensitivity", main = "")
lines(gbm_roc, col = "green", lwd = 2)
legend("bottomright",
       legend = c("Logistic Regression", "Gradient Boosting"),
       col = c("blue", "green"), lwd = 2)
dev.off()

saveRDS(logit_model, "models/logit_model.rds")
saveRDS(gbm_model, "models/gbm_model.rds")

print(metrics)
print(importance)
