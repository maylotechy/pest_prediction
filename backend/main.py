from fastapi import FastAPI, UploadFile, File, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
import pandas as pd
import joblib
import os
import io

# ==========================================
# 1. APPLICATION SETUP
# ==========================================
app = FastAPI(
    title="Agricultural Pest Risk Prediction System",
    description="Backend API for Pest Prediction Thesis",
    version="1.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], # Allow all origins for mobile testing flexibility
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ==========================================
# 2. MODEL LOADING LOGIC
# ==========================================
MODEL_DIR = "models"
MODEL_PATH = os.path.join(MODEL_DIR, "pest_outbreak_model.pkl")
SOIL_ENCODER_PATH = os.path.join(MODEL_DIR, "soil_encoder.pkl")
PEST_ENCODER_PATH = os.path.join(MODEL_DIR, "pest_encoder.pkl")
RISK_ENCODER_PATH = os.path.join(MODEL_DIR, "risk_encoder.pkl")

model = None
soil_encoder = None
pest_encoder = None
risk_encoder = None

def load_models():
    """Attempts to load the .pkl files from the models directory."""
    global model, soil_encoder, pest_encoder, risk_encoder
    try:
        if os.path.exists(MODEL_PATH):
            model = joblib.load(MODEL_PATH)
        if os.path.exists(SOIL_ENCODER_PATH):
            soil_encoder = joblib.load(SOIL_ENCODER_PATH)
        if os.path.exists(PEST_ENCODER_PATH):
            pest_encoder = joblib.load(PEST_ENCODER_PATH)
        if os.path.exists(RISK_ENCODER_PATH):
            risk_encoder = joblib.load(RISK_ENCODER_PATH)
        print("INFO: Thesis Models loaded successfully.")
    except Exception as e:
        print(f"WARNING: Could not load models. Exception: {e}")

# Initialize load
load_models()

# ==========================================
# 3. SCHEMA DEFINITIONS
# ==========================================
class PredictionInput(BaseModel):
    # Using alias mapping to accommodate special characters while maintaining valid Python variables
    Temperature_C: float
    Humidity_percent: float = Field(alias="Humidity_%")
    Rainfall_mm: float
    Soil_Condition: str
    Pest_Presence: str

# ==========================================
# 4. HELPER FUNCTIONS
# ==========================================
def get_management_recommendation(risk_level: str) -> str:
    """Generates an agricultural recommendation based on the Risk Level."""
    risk_level = str(risk_level).upper()
    if 'HIGH' in risk_level:
        return "Immediate Action: Apply appropriate chemical or organic pesticides, deploy pheromone traps, and isolate affected areas."
    elif 'MODERATE' in risk_level:
        return "Monitor Closely: Increase field inspections, clear surrounding weeds, and consider preventive natural predator introduction."
    else:
        return "Normal Operations: Continue regular irrigation, standard crop care practices, and routine soil monitoring."

def preprocess_features(df: pd.DataFrame) -> pd.DataFrame:
    """Encodes string features using pre-trained label encoders."""
    df_encoded = df.copy()
    
    # Extract proper column names, handling JSON vs CSV structures
    humidity_col = 'Humidity_%' if 'Humidity_%' in df_encoded.columns else 'Humidity_percent'
    
    # Encode Soil Condition
    if soil_encoder and 'Soil_Condition' in df_encoded.columns:
        df_encoded['Soil_Condition_Encoded'] = soil_encoder.transform(df_encoded['Soil_Condition'])
            
    # Encode Pest Presence
    if pest_encoder and 'Pest_Presence' in df_encoded.columns:
        df_encoded['Pest_Presence_Encoded'] = pest_encoder.transform(df_encoded['Pest_Presence'])
            
    # Standardize column names to match what the RF model expects based on the prompt
    cols_to_use = ['Temperature_C', humidity_col, 'Rainfall_mm', 'Soil_Condition_Encoded', 'Pest_Presence_Encoded']
    
    for col in cols_to_use:
        if col not in df_encoded.columns:
            # Fallback if Humidity wasn't mapped directly by name
            if col == humidity_col and 'Humidity_%' not in df_encoded.columns and 'Humidity_percent' not in df_encoded.columns:
                 raise ValueError(f"Missing required feature column: Humidity_%")
            raise ValueError(f"Missing required feature column: {col}")
    
    return df_encoded[cols_to_use]

# ==========================================
# 5. API ENDPOINTS
# ==========================================
@app.get("/")
async def root():
    """Minimal root endpoint."""
    return {"status": "ok"}

@app.get("/api/ping")
async def ping():
    """Ultra-lightweight endpoint for cron jobs to keep the server awake."""
    return "pong"

@app.post("/predict")
async def predict_single(data: PredictionInput):
    """
    Endpoint 1: Accepts a JSON payload of environmental features, 
    predicts the pest risk, and returns the risk level and recommendation.
    """
    if model is None:
        load_models() # Auto-retry if user just added the PKL files
        
    if model is None:
        raise HTTPException(status_code=500, detail="Model .pkl files are missing from the backend/models directory.")

    # Convert Pydantic object to dictionary, enforcing alias names (e.g. 'Humidity_%')
    data_dict = data.model_dump(by_alias=True)
    df = pd.DataFrame([data_dict])

    try:
        X = preprocess_features(df)
        prediction = model.predict(X)[0]
        
        risk_level = str(prediction)
        # Decode numeric target back to string (e.g., 0 -> "Low") if risk_encoder is present
        if risk_encoder:
            risk_level = str(risk_encoder.inverse_transform([prediction])[0])

        recommendation = get_management_recommendation(risk_level)

        return {
            "prediction": risk_level,
            "recommendation": recommendation
        }

    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))


@app.post("/upload_csv")
async def upload_csv_predictions(file: UploadFile = File(...)):
    """
    Endpoint 2: Accepts a CSV file containing historical/sensor dataframe, 
    applies bulk predictions, and returns a JSON list mapping inputs to outcomes.
    """
    if model is None:
        load_models()
        
    if model is None:
        raise HTTPException(status_code=500, detail="Model .pkl files are missing from the backend/models directory.")

    if not file.filename.endswith('.csv'):
        raise HTTPException(status_code=400, detail="File must be a valid .csv format.")

    try:
        contents = await file.read()
        df = pd.read_csv(io.StringIO(contents.decode('utf-8')))
        
        original_df = df.copy()
        X = preprocess_features(df)
        predictions = model.predict(X)
        
        results = []
        # Construct the JSON list of results
        for i, pred in enumerate(predictions):
            risk_level = str(pred)
            if risk_encoder:
                risk_level = str(risk_encoder.inverse_transform([pred])[0])
                
            recommendation = get_management_recommendation(risk_level)
            
            # Combine input values with predicted insights
            row_data = original_df.iloc[i].to_dict()
            row_data["predicted_risk"] = risk_level
            row_data["recommendation"] = recommendation
            
            results.append(row_data)

        return results

    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error processing CSV: {str(e)}")

if __name__ == "__main__":
    import uvicorn
    # Host on 0.0.0.0 to allow mobile devices to connect
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
