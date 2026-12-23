# Move a reserved listing to rented

In My Listings, a verified owner can mark a reserved rental listing as rented once the same accepted offer has a current active rental agreement for that owner, property, and renter. A repeat request for an already rented listing returns success for the verified owner. The transition leaves accepted offer terms and the agreement intact.

The database locks the listing before checking eligibility and holds the matched agreement and accepted offer through the status write. Staff without ownership and other users cannot make this owner transition. Public discovery already limits browse and map results to available listings, so a reserved listing stays hidden after it moves to rented. Simulation signatures remain local and use a separate draft workflow. The synthetic acceptance fixture supplies an active agreement.
