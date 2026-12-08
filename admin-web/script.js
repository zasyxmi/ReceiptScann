
const API_URL = "http://localhost:3000";

async function checkAPI() {

    const status = document.getElementById("status");

    status.textContent = "Checking connection...";
    status.className = "";

    try {
        const response = await fetch(`${API_URL}/api/health`);

        if (!response.ok) {
            throw new Error("API connection failed");
        }

        const data = await response.json();

        if (data.status !== "healthy") {
            throw new Error("Backend is unhealthy");
        }

        status.textContent = "Connected to ReceiptScan Backend";
        status.className = "connected";

    } catch (error) {

        status.textContent = "Backend connection failed";
        status.className = "disconnected";

        console.error(error);
    }
}

checkAPI();
