# Khoj – Supplier Portal Testing Documentation

## 1. Testing Overview

This document describes the functional testing performed on the Khoj Supplier Portal. The testing focused on verifying supplier authentication, dashboard functionality, listing management, enquiry handling, quotation submission, messaging, language support, and data privacy.

The purpose of these tests was to ensure that suppliers can manage their product listings, receive buyer enquiries, respond with quotations, and communicate effectively through the application.

### Testing Information

| Category | Details |
|---|---|
| **Tested By** | Niraj Neupane |
| **Testing Area** | Supplier Portal |
| **Device** | Android phone connected via USB |
| **Build Type** | Debug Build |
| **Backend** | Local API server with test data |
| **Test Account** | Verified supplier – Himalayan Steels |
| **Test Account Email** | orders@himalayansteels.com.np |

## 2. Functional Test Cases

The following test cases were executed to evaluate the functionality and reliability of the Supplier Portal.

| ID | Test Case | Testing Procedure | Expected Result | Status |
|---|---|---|---|---|
| TC-01 | Supplier Login | Navigate to Login → Select Supplier → Enter email and password. | User is redirected to the Supplier Dashboard instead of the Buyer application. | Pass |
| TC-02 | Role Validation | Attempt to log in as a buyer while the Supplier option is selected. | Access is denied and an appropriate error message is displayed. | Pass |
| TC-03 | Dashboard Statistics | Open the Supplier Dashboard. | Three published listings are displayed, and the new enquiry count matches the Enquiries tab. | Pass |
| TC-04 | Supplier Verification | Open the Supplier Dashboard. | The "Verified by Khoj" banner is displayed. | Pass |
| TC-05 | View My Listings | Navigate to the Listings tab. | Only Himalayan Steels' three listings are displayed, including their prices, stock levels, and statuses. | Pass |
| TC-06 | Add New Listing | Select Add Listing → Enter product name, price, unit, and stock → Publish. | The new listing appears in My Listings and the Buyer application. | Pass |
| TC-07 | Required Field Validation | Attempt to publish a listing without entering the product name or price. | Appropriate validation errors are displayed, and the listing is not saved. | Pass |
| TC-08 | Update Stock Status | Open the listing menu and select Low Stock. | The Buyer application displays the updated "Low Stock" status. | Pass |
| TC-09 | Unpublish Listing | Select Unpublish from the listing menu. | The listing is hidden from buyers but remains visible to the supplier. | Pass |
| TC-10 | Receive New Enquiry | Submit a buyer enquiry for TMT Steel Rod 12mm. | The enquiry appears on the Dashboard and Enquiries tab with a NEW label and notification badge. | Pass |
| TC-11 | Filter Enquiries | Navigate to Enquiries and select All, New, Replied, and Closed. | The displayed enquiry lists and counts correspond to their selected statuses. | Pass |
| TC-12 | Submit Quotation | Open an enquiry → Enter price, delivery days, transport cost, and message → Send Quote. | The buyer receives the quotation, and the enquiry status changes to Replied. | Pass |
| TC-13 | Quotation Validation | Enter alphabetic characters in the price field or a message containing fewer than five characters. | Validation errors are displayed, and the quotation is not submitted. | Pass |
| TC-14 | Display Requested Quantity | Open the quotation reply form. | The quantity requested by the buyer is displayed below their enquiry message. | Pass |
| TC-15 | Dynamic Button Label | Enter a price in the quotation reply form. | The button label changes dynamically from "Send reply" to "Send quote". | Pass |
| TC-16 | Enquiry Messaging | Send a message through the enquiry conversation. | The buyer receives the message within a few seconds. | Pass |
| TC-17 | Nepali Language Support | Change the application language to Nepali. | Supplier Portal labels and interface text are displayed in Nepali. | Pass |
| TC-18 | Supplier Data Privacy | Attempt to access another supplier's listings or enquiries. | Access is denied, and the requested resource returns a not-found response. | Pass |

## 3. Issues Identified and Resolved

During testing, two usability and functionality issues were identified. The following improvements were implemented.

### Issue 1: Dynamic Quotation Button Label

**Problem:**

The quotation submission button did not change its label from "Send reply" to "Send quote" when the supplier entered a price. The interface was not rebuilding when the price field value changed.

**Solution:**

The price input field was updated to listen for changes and trigger the necessary interface rebuild.

**Updated File:**
`lib/screens/supplier/enquiries_screen.dart`

**Outcome:**

The button label now updates dynamically when a price is entered, providing clearer feedback about the action being performed.

### Issue 2: Requested Quantity Visibility

**Problem:**

Suppliers had to navigate back to the original enquiry screen to check the quantity requested by the buyer before preparing a quotation.

**Solution:**

The buyer's requested quantity was added directly to the quotation reply form, beneath the enquiry message.

**Outcome:**

Suppliers can now view the requested quantity while preparing their quotations, reducing unnecessary navigation and improving the enquiry response workflow.

## 4. Testing Summary

A total of 18 functional test cases were executed for the Khoj Supplier Portal.

| Testing Metric | Result |
|---|---:|
| Total Test Cases | 18 |
| Passed | 18 |
| Failed | 0 |
| Pass Rate | 100% |

### Overall Result

All 18 documented test cases were marked as passed during the testing process. The tests covered the main supplier workflows, including authentication, dashboard statistics, product listing management, enquiry processing, quotation submission, messaging, bilingual functionality, and supplier data privacy.

The two issues identified during testing were addressed through interface improvements. These changes enhanced the quotation workflow and reduced unnecessary navigation for suppliers.

---

*Testing was performed on an Android device using a debug build connected to a local API server with test data. Results reflect the documented test environment and do not constitute comprehensive production or security testing.*