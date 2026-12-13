
import os
from pathlib import Path
from typing import Literal

import firebase_admin
from firebase_admin import credentials, auth
from fastapi.middleware.cors import CORSMiddleware
from fastapi import FastAPI, HTTPException, Depends
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from datetime import datetime
from pydantic import BaseModel, Field

from database import engine, test_database_connection


# Initialize Firebase Admin SDK
BASE_DIR = Path(__file__).resolve().parent
SERVICE_ACCOUNT_PATH = BASE_DIR / "firebase-service-account.json"

if not firebase_admin._apps:
    credential = credentials.Certificate(str(SERVICE_ACCOUNT_PATH))
    firebase_admin.initialize_app(credential)


app = FastAPI(
    title="WeRide API",
    description="Backend API for WeRide",
    version="1.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)
security = HTTPBearer()


class ProfileCreate(BaseModel):
  
     full_name: str
     phone_number: str | None = None
     university: str = "The University of Lahore"
     account_type: Literal["driver", "passenger", "both"] | None = None

class ProfileUpdate(BaseModel):
    full_name: str
    phone_number: str
    account_type: str

class RideCreate(BaseModel):
     origin: str
     destination: str
     departure_time: datetime
     seats_total: int = Field(gt=0)
     price_per_seat: float = Field(default=0, ge=0)
     notes: str | None = None

class BookingCreate(BaseModel):
    ride_id: str
    seats_booked: int = Field(default=1, gt=0)     
class SOSCreate(BaseModel):
    ride_id: str | None = None
    message: str = "Emergency alert triggered"
def verify_firebase_token(
    credentials: HTTPAuthorizationCredentials = Depends(security)
):
    try:
        token = credentials.credentials

        decoded_token = auth.verify_id_token(
            token,
            check_revoked=True
        )

        email = decoded_token.get("email", "")

        if not email.lower().endswith("@student.uol.edu.pk"):
            raise HTTPException(
                status_code=403,
                detail="Only UOL student accounts are allowed"
            )

        return decoded_token

    except HTTPException:
        raise

    except Exception as e:
        print(
            f"FIREBASE TOKEN ERROR: {type(e).__name__}: {e}",
            flush=True
        )

        raise HTTPException(
            status_code=401,
            detail="Invalid or expired Firebase token"
        )



@app.get("/")
def home():
    return {
        "message": "Welcome to WeRide API",
        "status": "Backend is running"
    }


@app.get("/health")
def health_check():
    return {"status": "healthy"}


@app.get("/db-check")
def database_check():
    try:
        result = test_database_connection()
        return {
            "database": "connected",
            "test_result": result
        }
    except SQLAlchemyError:
        raise HTTPException(
            status_code=500,
            detail="Database connection failed"
        )



@app.post("/profiles")
def create_profile(
    profile: ProfileCreate,
    user=Depends(verify_firebase_token)
):
    firebase_uid = user["uid"]
    email = user.get("email")

    if not email:
        raise HTTPException(
            status_code=400,
            detail="Firebase account has no email"
        )

    try:
        with engine.begin() as connection:
            result = connection.execute(
                text("""
                    INSERT INTO public.profiles
                    (firebase_uid, full_name, email, phone_number,
                     university, account_type)
                    VALUES
                    (:firebase_uid, :full_name, :email, :phone_number,
                     :university, :account_type)
                    ON CONFLICT (firebase_uid)
                    DO UPDATE SET
                        full_name = EXCLUDED.full_name,
                        email = EXCLUDED.email,
                        phone_number = EXCLUDED.phone_number,
                        university = EXCLUDED.university,
                        account_type = EXCLUDED.account_type
                    RETURNING firebase_uid, full_name, email,
                              phone_number, university, account_type
                """),
                {
                    "firebase_uid": firebase_uid,
                    "full_name": profile.full_name,
                    "email": email,
                    "phone_number": profile.phone_number,
                    "university": profile.university,
                    "account_type": profile.account_type
                }
            )

            return dict(result.mappings().one())

    except SQLAlchemyError:
        raise HTTPException(
            status_code=500,
            detail="Could not save student profile"
        )

    
@app.post("/rides")
def offer_ride(
    ride: RideCreate,
    user=Depends(verify_firebase_token)
):
    firebase_uid = user["uid"]

    try:
        with engine.begin() as connection:

            profile = connection.execute(
                text("""
                    SELECT firebase_uid
                    FROM public.profiles
                    WHERE firebase_uid = :uid
                """),
                {"uid": firebase_uid}
            ).first()

            if not profile:
                raise HTTPException(
                    status_code=404,
                    detail="Student profile not found"
                )

            result = connection.execute(
                text("""
                    INSERT INTO public.rides (
                        driver_uid,
                        origin,
                        destination,
                        departure_time,
                        seats_total,
                        seats_available,
                        price_per_seat,
                        notes
                    )
                    VALUES (
                        :driver_uid,
                        :origin,
                        :destination,
                        :departure_time,
                        :seats_total,
                        :seats_available,
                        :price_per_seat,
                        :notes
                    )
                    RETURNING *
                """),
                {
                    "driver_uid": firebase_uid,
                    "origin": ride.origin,
                    "destination": ride.destination,
                    "departure_time": ride.departure_time,
                    "seats_total": ride.seats_total,
                    "seats_available": ride.seats_total,
                    "price_per_seat": ride.price_per_seat,
                    "notes": ride.notes
                }
            )

            return dict(result.mappings().one())

    except HTTPException:
        raise

    except SQLAlchemyError as e:
        print("RIDE DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not save the offered ride"
        )


@app.get("/rides")
def get_available_rides(user=Depends(verify_firebase_token)):
    try:
        with engine.connect() as connection:
            result = connection.execute(
                text("""
                    SELECT
                        r.id,
                        r.driver_uid,
                        p.full_name AS driver_name,
                        r.origin,
                        r.destination,
                        r.departure_time,
                        r.seats_total,
                        r.seats_available,
                        r.price_per_seat,
                        r.notes,
                        r.status
                    FROM public.rides r
                    JOIN public.profiles p
                        ON r.driver_uid = p.firebase_uid
                    WHERE r.status = 'active'
                      AND r.seats_available > 0
                      AND r.departure_time >= NOW()
                    ORDER BY r.departure_time ASC
                """)
            )

            return [dict(row) for row in result.mappings().all()]

    except SQLAlchemyError as e:
        print("FETCH RIDES DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not fetch available rides"
        )


@app.post("/bookings", status_code=201)
def create_booking(
    booking: BookingCreate,
    user=Depends(verify_firebase_token)
):
    passenger_uid = user["uid"]

    try:
        with engine.begin() as connection:

            # 1. Lock the selected ride
            ride_result = connection.execute(
                text("""
                    SELECT
                        id,
                        driver_uid,
                        origin,
                        destination,
                        seats_available,
                        status,
                        departure_time
                    FROM public.rides
                    WHERE id = CAST(:ride_id AS UUID)
                    FOR UPDATE
                """),
                {"ride_id": booking.ride_id}
            )

            ride = ride_result.mappings().first()

            if not ride:
                raise HTTPException(
                    status_code=404,
                    detail="Ride not found"
                )

            # 2. Prevent drivers from booking their own rides
            if ride["driver_uid"] == passenger_uid:
                raise HTTPException(
                    status_code=400,
                    detail="You cannot book your own ride"
                )

            # 3. Check ride status
            if ride["status"] != "active":
                raise HTTPException(
                    status_code=400,
                    detail="This ride is not available"
                )

            if ride["departure_time"] <= datetime.now(
                ride["departure_time"].tzinfo
            ):
                raise HTTPException(
                    status_code=400,
                    detail="This ride has already departed"
                )

            # 4. Prevent duplicate active bookings
            existing_booking = connection.execute(
                text("""
                    SELECT id
                    FROM public.bookings
                    WHERE ride_id = CAST(:ride_id AS UUID)
                      AND passenger_uid = :passenger_uid
                      AND status = 'confirmed'
                """),
                {
                    "ride_id": booking.ride_id,
                    "passenger_uid": passenger_uid
                }
            ).first()

            if existing_booking:
                raise HTTPException(
                    status_code=409,
                    detail="You have already booked this ride"
                )

            # 5. Check available seats
            if booking.seats_booked > ride["seats_available"]:
                raise HTTPException(
                    status_code=400,
                    detail="Not enough seats available"
                )

            # 6. Get passenger's name
            passenger_result = connection.execute(
                text("""
                    SELECT full_name
                    FROM public.profiles
                    WHERE firebase_uid = :passenger_uid
                """),
                {"passenger_uid": passenger_uid}
            )

            passenger = passenger_result.mappings().first()

            if not passenger:
                raise HTTPException(
                    status_code=404,
                    detail="Passenger profile not found"
                )

            passenger_name = passenger["full_name"]

            # 7. Create the booking
            result = connection.execute(
                text("""
                    INSERT INTO public.bookings (
                        ride_id,
                        passenger_uid,
                        seats_booked,
                        status
                    )
                    VALUES (
                        CAST(:ride_id AS UUID),
                        :passenger_uid,
                        :seats_booked,
                        'confirmed'
                    )
                    RETURNING *
                """),
                {
                    "ride_id": booking.ride_id,
                    "passenger_uid": passenger_uid,
                    "seats_booked": booking.seats_booked
                }
            )

            new_booking = dict(result.mappings().one())

            # 8. Reduce available seats
            connection.execute(
                text("""
                    UPDATE public.rides
                    SET seats_available = seats_available - :seats_booked
                    WHERE id = CAST(:ride_id AS UUID)
                """),
                {
                    "ride_id": booking.ride_id,
                    "seats_booked": booking.seats_booked
                }
            )

            # 9. Notify the passenger
            connection.execute(
                text("""
                    INSERT INTO public.notifications (
                        user_uid,
                        type,
                        title,
                        message,
                        related_ride_id,
                        related_booking_id
                    )
                    VALUES (
                        :user_uid,
                        'booking_confirmed',
                        'Booking Confirmed',
                        :message,
                        CAST(:ride_id AS UUID),
                        CAST(:booking_id AS UUID)
                    )
                """),
                {
                    "user_uid": passenger_uid,
                    "message": (
                        f"Your booking from {ride['origin']} "
                        f"to {ride['destination']} has been confirmed."
                    ),
                    "ride_id": booking.ride_id,
                    "booking_id": new_booking["id"]
                }
            )

            # 10. Notify the driver
            connection.execute(
                text("""
                    INSERT INTO public.notifications (
                        user_uid,
                        type,
                        title,
                        message,
                        related_ride_id,
                        related_booking_id
                    )
                    VALUES (
                        :user_uid,
                        'new_booking',
                        'New Booking',
                        :message,
                        CAST(:ride_id AS UUID),
                        CAST(:booking_id AS UUID)
                    )
                """),
                {
                    "user_uid": ride["driver_uid"],
                    "message": (
                        f"{passenger_name} booked "
                        f"{booking.seats_booked} seat(s) on your ride "
                        f"from {ride['origin']} to {ride['destination']}."
                    ),
                    "ride_id": booking.ride_id,
                    "booking_id": new_booking["id"]
                }
            )

            return {
                "message": "Ride booked successfully",
                "booking": new_booking
            }

    except HTTPException:
        raise

    except SQLAlchemyError as e:
        print("BOOKING DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not create booking"
        )

@app.get("/bookings")
def get_my_bookings(user=Depends(verify_firebase_token)):
    passenger_uid = user["uid"]

    try:
        with engine.connect() as connection:
            result = connection.execute(
                text("""
                    SELECT
                        b.id AS booking_id,
                        b.ride_id,
                        b.seats_booked,
                        b.status AS booking_status,
                        b.created_at AS booked_at,
                        r.driver_uid,
                        p.full_name AS driver_name,
                        r.origin,
                        r.destination,
                        r.departure_time,
                        r.price_per_seat,
                        r.status AS ride_status
                    FROM public.bookings b
                    JOIN public.rides r
                        ON b.ride_id = r.id
                    JOIN public.profiles p
                        ON r.driver_uid = p.firebase_uid
                    WHERE b.passenger_uid = :passenger_uid
                    ORDER BY b.created_at DESC
                """),
                {"passenger_uid": passenger_uid}
            )

            return [
                dict(row)
                for row in result.mappings().all()
            ]

    except SQLAlchemyError as e:
        print("FETCH BOOKINGS DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not fetch your joined rides"
        )

@app.get("/my-rides")
def get_my_offered_rides(user=Depends(verify_firebase_token)):
    driver_uid = user["uid"]

    try:
        with engine.connect() as connection:
            result = connection.execute(
                text("""
                    SELECT
                        id,
                        origin,
                        destination,
                        departure_time,
                        seats_total,
                        seats_available,
                        price_per_seat,
                        notes,
                        status
                    FROM public.rides
                    WHERE driver_uid = :driver_uid
                    ORDER BY departure_time DESC
                """),
                {"driver_uid": driver_uid}
            )

            return [dict(row) for row in result.mappings().all()]

    except SQLAlchemyError as e:
        print("FETCH MY RIDES DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not fetch your offered rides"
        )



@app.patch("/bookings/{booking_id}/cancel")
def cancel_booking(
    booking_id: str,
    user=Depends(verify_firebase_token)
):
    passenger_uid = user["uid"]

    try:
        with engine.begin() as connection:

            # 1. Find and lock the booking and its ride
            result = connection.execute(
                text("""
                    SELECT
                        b.id,
                        b.ride_id,
                        b.seats_booked,
                        b.status,
                        r.driver_uid,
                        r.origin,
                        r.destination,
                        r.status AS ride_status
                    FROM public.bookings b
                    JOIN public.rides r ON b.ride_id = r.id
                    WHERE b.id = CAST(:booking_id AS UUID)
                      AND b.passenger_uid = :passenger_uid
                    FOR UPDATE OF b, r
                """),
                {
                    "booking_id": booking_id,
                    "passenger_uid": passenger_uid
                }
            )

            booking = result.mappings().first()

            if not booking:
                raise HTTPException(
                    status_code=404,
                    detail="Booking not found"
                )

            # 2. Prevent repeated cancellation
            if booking["status"] == "cancelled":
                raise HTTPException(
                    status_code=400,
                    detail="Booking is already cancelled"
                )

            # 3. Check ride status
            if booking["ride_status"] != "active":
                raise HTTPException(
                    status_code=400,
                    detail="This ride can no longer be cancelled"
                )

            # 4. Get passenger name
            passenger_result = connection.execute(
                text("""
                    SELECT full_name
                    FROM public.profiles
                    WHERE firebase_uid = :passenger_uid
                """),
                {"passenger_uid": passenger_uid}
            )

            passenger = passenger_result.mappings().first()

            if not passenger:
                raise HTTPException(
                    status_code=404,
                    detail="Passenger profile not found"
                )

            passenger_name = passenger["full_name"]

            # 5. Update booking status
            connection.execute(
                text("""
                    UPDATE public.bookings
                    SET status = 'cancelled'
                    WHERE id = CAST(:booking_id AS UUID)
                """),
                {"booking_id": booking_id}
            )

            # 6. Restore available seats
            connection.execute(
                text("""
                    UPDATE public.rides
                    SET seats_available = seats_available + :seats
                    WHERE id = CAST(:ride_id AS UUID)
                """),
                {
                    "ride_id": str(booking["ride_id"]),
                    "seats": booking["seats_booked"]
                }
            )

            # 7. Notify the driver
            connection.execute(
                text("""
                    INSERT INTO public.notifications (
                        user_uid,
                        type,
                        title,
                        message,
                        related_ride_id,
                        related_booking_id
                    )
                    VALUES (
                        :user_uid,
                        'booking_cancelled',
                        'Booking Cancelled',
                        :message,
                        CAST(:ride_id AS UUID),
                        CAST(:booking_id AS UUID)
                    )
                """),
                {
                    "user_uid": booking["driver_uid"],
                    "message": (
                        f"{passenger_name} cancelled their booking "
                        f"for your ride from {booking['origin']} "
                        f"to {booking['destination']}. "
                        f"{booking['seats_booked']} seat(s) are now available."
                    ),
                    "ride_id": str(booking["ride_id"]),
                    "booking_id": booking_id
                }
            )

            return {
                "message": "Booking cancelled successfully"
            }

    except HTTPException:
        raise

    except SQLAlchemyError as e:
        print("CANCEL BOOKING DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not cancel booking"
        )


@app.post("/sos", status_code=201)
def create_sos_alert(
    sos: SOSCreate,
    user=Depends(verify_firebase_token)
):
    user_uid = user["uid"]

    try:
        with engine.begin() as connection:

            # Verify that the user has a student profile
            profile = connection.execute(
                text("""
                    SELECT firebase_uid
                    FROM public.profiles
                    WHERE firebase_uid = :user_uid
                """),
                {"user_uid": user_uid}
            ).first()

            if not profile:
                raise HTTPException(
                    status_code=404,
                    detail="Student profile not found"
                )

            # If a ride ID is provided, verify the user's association
            if sos.ride_id:
                ride = connection.execute(
                    text("""
                        SELECT r.id
                        FROM public.rides r
                        WHERE r.id = CAST(:ride_id AS UUID)
                          AND (
                              r.driver_uid = :user_uid
                              OR EXISTS (
                                  SELECT 1
                                  FROM public.bookings b
                                  WHERE b.ride_id = r.id
                                    AND b.passenger_uid = :user_uid
                                    AND b.status = 'confirmed'
                              )
                          )
                    """),
                    {
                        "ride_id": sos.ride_id,
                        "user_uid": user_uid
                    }
                ).first()

                if not ride:
                    raise HTTPException(
                        status_code=404,
                        detail="Associated ride not found"
                    )

            # Save the SOS alert
            result = connection.execute(
                text("""
                    INSERT INTO public.sos_alerts (
                        user_uid,
                        ride_id,
                        message
                    )
                    VALUES (
                        :user_uid,
                        CAST(:ride_id AS UUID),
                        :message
                    )
                    RETURNING id, user_uid, ride_id, message, created_at
                """),
                {
                    "user_uid": user_uid,
                    "ride_id": sos.ride_id,
                    "message": sos.message
                }
            )

            return {
                "message": "SOS alert recorded successfully",
                "alert": dict(result.mappings().one())
            }

    except HTTPException:
        raise

    except SQLAlchemyError as e:
        print("SOS DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not record SOS alert"
        )

@app.get("/profiles/me")
def get_my_profile(user=Depends(verify_firebase_token)):
    user_uid = user["uid"]

    try:
        with engine.connect() as connection:
            result = connection.execute(
                text("""
                    SELECT
                        full_name,
                        email,
                        phone_number,
                        university,
                        account_type
                    FROM public.profiles
                    WHERE firebase_uid = :user_uid
                """),
                {"user_uid": user_uid}
            ).mappings().first()

            if not result:
                raise HTTPException(
                    status_code=404,
                    detail="Student profile not found"
                )

            return dict(result)

    except HTTPException:
        raise
    except SQLAlchemyError as e:
        print("PROFILE DATABASE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not retrieve student profile"
        )


@app.patch("/profiles/me")
def update_my_profile(
    profile: ProfileUpdate,
    user=Depends(verify_firebase_token)
):
    firebase_uid = user["uid"]

    # Validate input
    if not profile.full_name.strip():
        raise HTTPException(
            status_code=400,
            detail="Full name cannot be empty"
        )

    if not profile.phone_number.strip():
        raise HTTPException(
            status_code=400,
            detail="Phone number cannot be empty"
        )

    if profile.account_type not in ["driver", "passenger", "both"]:
        raise HTTPException(
            status_code=400,
            detail="Invalid account type"
        )

    try:
        with engine.begin() as connection:
            result = connection.execute(
                text("""
                    UPDATE public.profiles
                    SET
                        full_name = :full_name,
                        phone_number = :phone_number,
                        account_type = :account_type
                    WHERE firebase_uid = :firebase_uid
                    RETURNING
                        full_name,
                        email,
                        phone_number,
                        university,
                        account_type
                """),
                {
                    "firebase_uid": firebase_uid,
                    "full_name": profile.full_name.strip(),
                    "phone_number": profile.phone_number.strip(),
                    "account_type": profile.account_type
                }
            )

            updated_profile = result.mappings().first()

            if not updated_profile:
                raise HTTPException(
                    status_code=404,
                    detail="Student profile not found"
                )

            return {
                "message": "Profile updated successfully",
                "profile": dict(updated_profile)
            }

    except HTTPException:
        raise

    except SQLAlchemyError as e:
        print("PROFILE UPDATE ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not update student profile"
        )

    
# ==============================
# NOTIFICATIONS
# ==============================

@app.get("/notifications")
def get_notifications(
    user=Depends(verify_firebase_token)
):
    firebase_uid = user["uid"]

    try:
        with engine.connect() as connection:

            result = connection.execute(
                text("""
                    SELECT
                        id,
                        type,
                        title,
                        message,
                        related_ride_id,
                        related_booking_id,
                        is_read,
                        created_at
                    FROM public.notifications
                    WHERE user_uid = :firebase_uid
                    ORDER BY created_at DESC
                    LIMIT 50
                """),
                {"firebase_uid": firebase_uid}
            )

            notifications = [
                dict(row)
                for row in result.mappings().all()
            ]

            unread_result = connection.execute(
                text("""
                    SELECT COUNT(*)
                    FROM public.notifications
                    WHERE user_uid = :firebase_uid
                    AND is_read = FALSE
                """),
                {"firebase_uid": firebase_uid}
            )

            unread_count = unread_result.scalar()

            return {
                "notifications": notifications,
                "unread_count": unread_count
            }

    except SQLAlchemyError as e:
        print("GET NOTIFICATIONS ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not load notifications"
        )


@app.patch("/notifications/{notification_id}/read")
def mark_notification_read(
    notification_id: str,
    user=Depends(verify_firebase_token)
):
    firebase_uid = user["uid"]

    try:
        with engine.begin() as connection:

            result = connection.execute(
                text("""
                    UPDATE public.notifications
                    SET is_read = TRUE
                    WHERE id = :notification_id
                    AND user_uid = :firebase_uid
                    RETURNING id, is_read
                """),
                {
                    "notification_id": notification_id,
                    "firebase_uid": firebase_uid
                }
            )

            notification = result.mappings().first()

            if not notification:
                raise HTTPException(
                    status_code=404,
                    detail="Notification not found"
                )

            return {
                "message": "Notification marked as read",
                "notification": dict(notification)
            }

    except HTTPException:
        raise
    except SQLAlchemyError as e:
        print("MARK NOTIFICATION ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not update notification"
        )


@app.patch("/notifications/read-all")
def mark_all_notifications_read(
    user=Depends(verify_firebase_token)
):
    firebase_uid = user["uid"]

    try:
        with engine.begin() as connection:

            result = connection.execute(
                text("""
                    UPDATE public.notifications
                    SET is_read = TRUE
                    WHERE user_uid = :firebase_uid
                    AND is_read = FALSE
                """),
                {"firebase_uid": firebase_uid}
            )

            return {
                "message": "All notifications marked as read",
                "updated_count": result.rowcount
            }

    except SQLAlchemyError as e:
        print("MARK ALL NOTIFICATIONS ERROR:", repr(e), flush=True)
        raise HTTPException(
            status_code=500,
            detail="Could not update notifications"
        )
