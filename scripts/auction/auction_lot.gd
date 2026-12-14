class_name AuctionLot
extends RefCounted
## One lot on the auction board (GDD §8.2). HIDDEN: holds the generated
## specimen. The UI only ever gets an AuctionLotView.

var lot_id: String
var instance: SpecimenInstance
var price: int
## What the seller claims it is (always a real specimen name, whatever it is).
var claimed_name: String
var seller_note: String
