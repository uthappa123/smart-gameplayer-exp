# Player Churn Prediction Pipeline
# Azure Machine Learning pipeline for predicting player churn risk

import argparse
import logging
from pathlib import Path
from typing import Tuple

import pandas as pd
import numpy as np
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier, GradientBoostingClassifier
from sklearn.metrics import classification_report, roc_auc_score, precision_recall_curve
import mlflow
import mlflow.sklearn
from azure.ai.ml import MLClient
from azure.identity import DefaultAzureCredential

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

class ChurnPredictor:
    """
    Machine learning model for predicting player churn
    Based on player behavior, engagement, QoE trends, and spend patterns
    """
    
    def __init__(self, model_type: str = "gradient_boosting"):
        self.model_type = model_type
        self.model = None
        self.feature_columns = [
            # Engagement features
            'player_tenure_days',
            'session_frequency_7d',
            'session_frequency_14d',
            'session_frequency_30d',
            'avg_session_duration_min',
            'session_duration_trend',
            'last_session_days_ago',
            
            # QoE features
            'avg_qoe_score_7d',
            'avg_qoe_score_30d',
            'qoe_score_trend',
            'avg_latency_7d',
            'avg_fps_7d',
            'crash_count_30d',
            'disconnect_count_30d',
            
            # Progression features
            'achievement_completion_rate',
            'level_progress',
            'matches_played_7d',
            'matches_played_30d',
            'win_rate',
            
            # Social features
            'friend_count',
            'guild_active',
            'messages_sent_7d',
            'team_play_ratio',
            
            # Monetization features
            'total_spend_usd',
            'days_since_last_purchase',
            'purchase_count_30d',
            'arpu_30d',
            'is_whale',  # Top 5% spenders
            
            # Device features
            'device_type_mobile',
            'device_type_pc',
            'device_type_console',
            'platform_changes_30d'
        ]
        
    def load_data(self, data_path: str) -> pd.DataFrame:
        """Load training data from ADLS or local storage"""
        logger.info(f"Loading data from {data_path}")
        
        # In production, this would read from ADLS Gen2
        df = pd.read_parquet(data_path)
        
        logger.info(f"Loaded {len(df)} records")
        logger.info(f"Churn rate: {df['churned'].mean():.2%}")
        
        return df
    
    def engineer_features(self, df: pd.DataFrame) -> pd.DataFrame:
        """Feature engineering for churn prediction"""
        logger.info("Engineering features...")
        
        # Calculate trends
        df['session_duration_trend'] = (
            df['avg_session_duration_7d'] - df['avg_session_duration_30d']
        ) / (df['avg_session_duration_30d'] + 1)
        
        df['qoe_score_trend'] = (
            df['avg_qoe_score_7d'] - df['avg_qoe_score_30d']
        ) / (df['avg_qoe_score_30d'] + 1)
        
        # Device type one-hot encoding
        df['device_type_mobile'] = (df['device_type'] == 'mobile').astype(int)
        df['device_type_pc'] = (df['device_type'] == 'pc').astype(int)
        df['device_type_console'] = (df['device_type'] == 'console').astype(int)
        
        # Identify whales (top 5% spenders)
        spend_threshold = df['total_spend_usd'].quantile(0.95)
        df['is_whale'] = (df['total_spend_usd'] >= spend_threshold).astype(int)
        
        # Handle missing values
        df = df.fillna(0)
        
        return df
    
    def train(
        self, 
        X_train: pd.DataFrame, 
        y_train: pd.Series,
        X_val: pd.DataFrame,
        y_val: pd.Series
    ) -> None:
        """Train churn prediction model"""
        logger.info(f"Training {self.model_type} model...")
        
        mlflow.start_run()
        
        # Log parameters
        mlflow.log_param("model_type", self.model_type)
        mlflow.log_param("n_features", len(self.feature_columns))
        mlflow.log_param("train_samples", len(X_train))
        mlflow.log_param("val_samples", len(X_val))
        
        if self.model_type == "random_forest":
            self.model = RandomForestClassifier(
                n_estimators=200,
                max_depth=15,
                min_samples_split=20,
                min_samples_leaf=10,
                class_weight='balanced',
                random_state=42,
                n_jobs=-1
            )
            mlflow.log_params({
                "n_estimators": 200,
                "max_depth": 15,
                "min_samples_split": 20,
                "min_samples_leaf": 10
            })
        
        elif self.model_type == "gradient_boosting":
            self.model = GradientBoostingClassifier(
                n_estimators=200,
                learning_rate=0.1,
                max_depth=6,
                min_samples_split=20,
                min_samples_leaf=10,
                subsample=0.8,
                random_state=42
            )
            mlflow.log_params({
                "n_estimators": 200,
                "learning_rate": 0.1,
                "max_depth": 6,
                "subsample": 0.8
            })
        
        # Train model
        self.model.fit(X_train[self.feature_columns], y_train)
        
        # Evaluate on validation set
        y_pred = self.model.predict(X_val[self.feature_columns])
        y_pred_proba = self.model.predict_proba(X_val[self.feature_columns])[:, 1]
        
        # Metrics
        auc_score = roc_auc_score(y_val, y_pred_proba)
        
        logger.info(f"Validation AUC: {auc_score:.4f}")
        logger.info("\nClassification Report:")
        logger.info(classification_report(y_val, y_pred))
        
        # Log metrics
        mlflow.log_metric("val_auc", auc_score)
        
        # Feature importance
        if hasattr(self.model, 'feature_importances_'):
            feature_importance = pd.DataFrame({
                'feature': self.feature_columns,
                'importance': self.model.feature_importances_
            }).sort_values('importance', ascending=False)
            
            logger.info("\nTop 10 Features:")
            logger.info(feature_importance.head(10))
            
            # Log feature importance as artifact
            feature_importance.to_csv("feature_importance.csv", index=False)
            mlflow.log_artifact("feature_importance.csv")
        
        # Log model
        mlflow.sklearn.log_model(
            self.model,
            "churn_model",
            registered_model_name="player_churn_predictor"
        )
        
        mlflow.end_run()
    
    def predict_churn_risk(self, player_data: pd.DataFrame) -> pd.DataFrame:
        """Predict churn risk for players"""
        if self.model is None:
            raise ValueError("Model not trained. Call train() first.")
        
        # Get churn probabilities
        churn_proba = self.model.predict_proba(player_data[self.feature_columns])[:, 1]
        
        # Categorize risk
        player_data['churn_probability'] = churn_proba
        player_data['churn_risk'] = pd.cut(
            churn_proba,
            bins=[0, 0.3, 0.6, 1.0],
            labels=['Low', 'Medium', 'High']
        )
        
        return player_data


def main():
    parser = argparse.ArgumentParser(description="Train player churn prediction model")
    parser.add_argument("--data-path", type=str, required=True, help="Path to training data")
    parser.add_argument("--model-type", type=str, default="gradient_boosting", 
                        choices=["random_forest", "gradient_boosting"])
    parser.add_argument("--test-size", type=float, default=0.2)
    
    args = parser.parse_args()
    
    # Initialize predictor
    predictor = ChurnPredictor(model_type=args.model_type)
    
    # Load data
    df = predictor.load_data(args.data_path)
    
    # Engineer features
    df = predictor.engineer_features(df)
    
    # Split data
    X = df.drop(columns=['churned', 'player_id'])
    y = df['churned']
    
    X_train, X_val, y_train, y_val = train_test_split(
        X, y, 
        test_size=args.test_size, 
        random_state=42,
        stratify=y
    )
    
    # Train model
    predictor.train(X_train, y_train, X_val, y_val)
    
    logger.info("Training completed successfully!")


if __name__ == "__main__":
    main()
